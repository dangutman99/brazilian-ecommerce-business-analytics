# =============================================================================
# PbiDesktop.psm1
# Capa de conexión con Power BI Desktop para automatizar el proyecto PBIP.
#
# Solo usa componentes que ya están instalados:
#   - Windows PowerShell 5.1 (.NET Framework).
#   - Las bibliotecas que incluye Power BI Desktop en su carpeta bin:
#       Microsoft.PowerBI.Tabular.dll       (Tabular Object Model: TMDL, modelo, actualización)
#       Microsoft.PowerBI.AdomdClient.dll   (consultas DAX)
#   - Power BI Desktop Bridge: canalización con nombre local (JSON-RPC 2.0) que expone
#     Power BI Desktop para consultar su estado, recargar el proyecto y capturar páginas.
# No instala nada ni cambia ninguna configuración de Power BI Desktop.
# =============================================================================

Set-StrictMode -Version 2.0

function Get-PbiDesktopInstall {
    <# Localiza Power BI Desktop (versión de Microsoft Store o instalador clásico). #>
    $store = Get-AppxPackage -Name "Microsoft.MicrosoftPowerBIDesktop" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($store) {
        return [pscustomobject]@{
            Edition       = "Microsoft Store"
            Version       = $store.Version.ToString()
            Bin           = Join-Path $store.InstallLocation "bin"
            Launcher      = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\PBIDesktopStore.exe"
            WorkspaceRoot = Join-Path $env:USERPROFILE "Microsoft\Power BI Desktop Store App\AnalysisServicesWorkspaces"
        }
    }
    $classic = Join-Path $env:ProgramFiles "Microsoft Power BI Desktop\bin"
    if (Test-Path (Join-Path $classic "PBIDesktop.exe")) {
        return [pscustomobject]@{
            Edition       = "Installer"
            Version       = (Get-Item (Join-Path $classic "PBIDesktop.exe")).VersionInfo.ProductVersion
            Bin           = $classic
            Launcher      = Join-Path $classic "PBIDesktop.exe"
            WorkspaceRoot = Join-Path $env:LOCALAPPDATA "Microsoft\Power BI Desktop\AnalysisServicesWorkspaces"
        }
    }
    throw "No se encuentra Power BI Desktop en este equipo."
}

function Import-PbiLibraries {
    <# Carga TOM y ADOMD.NET desde la carpeta de Power BI Desktop (una sola vez por sesión). #>
    param([Parameter(Mandatory)]$Install)
    foreach ($name in @("Microsoft.PowerBI.Tabular.dll", "Microsoft.PowerBI.AdomdClient.dll")) {
        $loaded = [AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.ManifestModule.Name -eq $name }
        if (-not $loaded) { [void][System.Reflection.Assembly]::LoadFrom((Join-Path $Install.Bin $name)) }
    }
}

# -----------------------------------------------------------------------------
# Power BI Desktop Bridge
# -----------------------------------------------------------------------------
function Invoke-PbiBridge {
    <# Llama a un método del Bridge de un proceso de Power BI Desktop y devuelve "result". #>
    param(
        [Parameter(Mandatory)][int]$ProcessId,
        [Parameter(Mandatory)][string]$Method,
        [hashtable]$Arguments = @{},
        [int]$TimeoutMs = 15000
    )
    $client = New-Object System.IO.Pipes.NamedPipeClientStream(".", "pbi-desktop-bridge-$ProcessId", [System.IO.Pipes.PipeDirection]::InOut)
    try {
        $client.Connect($TimeoutMs)
        $request = @{ jsonrpc = "2.0"; id = 1; method = $Method; params = @{ client = "olist-powerbi-tools"; args = $Arguments } }
        $body = [System.Text.Encoding]::UTF8.GetBytes(($request | ConvertTo-Json -Depth 10 -Compress))
        $header = [System.Text.Encoding]::ASCII.GetBytes("Content-Length: $($body.Length)`r`n`r`n")
        $client.Write($header, 0, $header.Length)
        $client.Write($body, 0, $body.Length)
        $client.Flush()
        $headerText = New-Object System.Text.StringBuilder
        while (-not $headerText.ToString().EndsWith("`r`n`r`n")) {
            $byte = $client.ReadByte()
            if ($byte -lt 0) { throw "El Bridge cerró la conexión." }
            [void]$headerText.Append([char]$byte)
        }
        $length = [int]([regex]::Match($headerText.ToString(), "Content-Length:\s*(\d+)").Groups[1].Value)
        $buffer = New-Object byte[] $length
        $read = 0
        while ($read -lt $length) {
            $count = $client.Read($buffer, $read, $length - $read)
            if ($count -le 0) { throw "El Bridge cerró la conexión." }
            $read += $count
        }
    }
    finally { $client.Dispose() }
    $response = [System.Text.Encoding]::UTF8.GetString($buffer) | ConvertFrom-Json
    if ($response.PSObject.Properties.Name -contains "error" -and $response.error) {
        throw "Bridge ($Method): $($response.error.message)"
    }
    return $response.result
}

function Test-PbiBridge {
    param([Parameter(Mandatory)][int]$ProcessId)
    return [bool]([System.IO.Directory]::GetFiles("\\.\pipe\") | Where-Object { $_ -like "*pbi-desktop-bridge-$ProcessId" })
}

# -----------------------------------------------------------------------------
# Instancias de Power BI Desktop y de su motor local (Analysis Services)
# -----------------------------------------------------------------------------
function Get-PbiEnginePort {
    <# Puerto del motor local (msmdsrv) que pertenece a un proceso de Power BI Desktop. #>
    param([Parameter(Mandatory)][int]$ProcessId)
    $engine = Get-CimInstance Win32_Process -Filter "Name = 'msmdsrv.exe' AND ParentProcessId = $ProcessId" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $engine) { return $null }
    $match = [regex]::Match($engine.CommandLine, '-s\s+"([^"]+)"')
    if (-not $match.Success) { return $null }
    $portFile = Join-Path $match.Groups[1].Value "msmdsrv.port.txt"
    if (-not (Test-Path $portFile)) { return $null }
    $port = (Get-Content $portFile -Encoding Unicode | Out-String).Trim()
    if ($port -match '^\d+$') { return [int]$port }
    return $null
}

function Find-PbiInstance {
    <# Busca una ventana de Power BI Desktop que tenga abierto el proyecto indicado. #>
    param([Parameter(Mandatory)][string]$ProjectPath)
    $target = [System.IO.Path]::GetFullPath($ProjectPath)
    foreach ($process in @(Get-Process PBIDesktop -ErrorAction SilentlyContinue)) {
        if (-not (Test-PbiBridge -ProcessId $process.Id)) { continue }
        try { $state = Invoke-PbiBridge -ProcessId $process.Id -Method "application.state.get/v1" -TimeoutMs 5000 } catch { continue }
        if ($state.currentFilePath -and ([System.IO.Path]::GetFullPath($state.currentFilePath) -ieq $target)) {
            return [pscustomobject]@{
                ProcessId         = $process.Id
                Port              = Get-PbiEnginePort -ProcessId $process.Id
                HasUnsavedChanges = [bool]$state.hasUnsavedChanges
            }
        }
    }
    return $null
}

function Open-PbiProject {
    <# Abre el proyecto en Power BI Desktop (o reutiliza la ventana que ya lo tiene abierto)
       y espera a que el Bridge y el modelo estén disponibles. #>
    param(
        [Parameter(Mandatory)]$Install,
        [Parameter(Mandatory)][string]$ProjectPath,
        [int]$TimeoutSeconds = 600
    )
    $instance = Find-PbiInstance -ProjectPath $ProjectPath
    $launched = $false
    if (-not $instance) {
        $before = @(Get-Process PBIDesktop -ErrorAction SilentlyContinue | ForEach-Object Id)
        Start-Process -FilePath $Install.Launcher -ArgumentList ('"' + $ProjectPath + '"') | Out-Null
        $launched = $true
    }
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if (-not $instance) { $instance = Find-PbiInstance -ProjectPath $ProjectPath }
        if ($instance -and -not $instance.Port) { $instance.Port = Get-PbiEnginePort -ProcessId $instance.ProcessId }
        if ($instance -and $instance.Port) {
            try {
                $server = Connect-PbiEngine -Port $instance.Port
                $ready = $server.Databases.Count -gt 0 -and $server.Databases[0].Model.Tables.Count -gt 0
                $server.Disconnect()
                if ($ready) {
                    $instance | Add-Member -NotePropertyName Launched -NotePropertyValue $launched -Force
                    return $instance
                }
            } catch { }
        }
        Start-Sleep -Seconds 3
    }
    throw "Power BI Desktop no ha abierto el proyecto en $TimeoutSeconds s."
}

function Connect-PbiEngine {
    param([Parameter(Mandatory)][int]$Port)
    $server = New-Object Microsoft.AnalysisServices.Tabular.Server
    $server.Connect("Data Source=localhost:$Port")
    return $server
}

# -----------------------------------------------------------------------------
# Consultas DAX
# -----------------------------------------------------------------------------
function Open-PbiDaxConnection {
    param([Parameter(Mandatory)][int]$Port)
    $connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$Port")
    $connection.Open()
    return $connection
}

function Invoke-PbiDax {
    <# Ejecuta una consulta DAX y devuelve una fila por objeto. Los nombres de columna se
       simplifican: "[ok]" -> "ok", "dim_date[year_month]" -> "year_month". #>
    param(
        [Parameter(Mandatory)]$Connection,
        [Parameter(Mandatory)][string]$Query,
        [int]$TimeoutSeconds = 900
    )
    $command = $Connection.CreateCommand()
    $command.CommandText = $Query
    $command.CommandTimeout = $TimeoutSeconds
    $reader = $command.ExecuteReader()
    $rows = New-Object System.Collections.Generic.List[object]
    try {
        $names = @()
        for ($i = 0; $i -lt $reader.FieldCount; $i++) {
            $raw = $reader.GetName($i)
            $match = [regex]::Match($raw, '\[([^\]]*)\]$')
            $names += $(if ($match.Success) { $match.Groups[1].Value } else { $raw })
        }
        while ($reader.Read()) {
            $row = [ordered]@{}
            for ($i = 0; $i -lt $reader.FieldCount; $i++) {
                $value = $reader.GetValue($i)
                $row[$names[$i]] = $(if ($value -is [System.DBNull]) { $null } else { $value })
            }
            $rows.Add([pscustomobject]$row)
        }
    }
    finally { $reader.Close() }
    return $rows.ToArray()
}

# -----------------------------------------------------------------------------
# Utilidades de modelo (sin conexión)
# -----------------------------------------------------------------------------
function Read-PbiTmdl {
    <# Lee la carpeta TMDL con el mismo serializador que usa Power BI Desktop. #>
    param([Parameter(Mandatory)][string]$DefinitionFolder)
    return [Microsoft.AnalysisServices.Tabular.TmdlSerializer]::DeserializeDatabaseFromFolder($DefinitionFolder)
}

function Get-PbiValidationErrors {
    param([Parameter(Mandatory)]$Database)
    $result = $Database.Model.Validate()
    return @($result.Errors | ForEach-Object { "$($_.Source.Name): $($_.Message)" })
}

# -----------------------------------------------------------------------------
# Capturas de página (Power BI Desktop Bridge)
# -----------------------------------------------------------------------------
function Save-PbiPageSnapshots {
    <# Captura cada página del informe (orden de pages.json) como PNG en OutputFolder.
       Cada página se captura dos veces: la primera fuerza su renderizado completo. #>
    param(
        [Parameter(Mandatory)][int]$ProcessId,
        [Parameter(Mandatory)][string]$ReportDefinitionFolder,
        [Parameter(Mandatory)][string]$OutputFolder,
        [double]$Scale = 1.5,
        [int]$SettleSeconds = 6
    )
    $pagesFile = Join-Path $ReportDefinitionFolder "pages\pages.json"
    $order = ([System.IO.File]::ReadAllText($pagesFile) | ConvertFrom-Json).pageOrder
    New-Item -ItemType Directory -Force $OutputFolder | Out-Null
    # Pasada de calentamiento: se visita cada página para que lance y termine sus consultas.
    # Una página a medio cargar puede dar dos capturas iguales (indicadores de carga).
    foreach ($pageId in $order) {
        try {
            [void](Invoke-PbiBridge -ProcessId $ProcessId -Method "report.snapshot.capture/v1" -Arguments @{ pageId = $pageId; scale = 1.0 } -TimeoutMs 120000)
        } catch { }
        Start-Sleep -Seconds $SettleSeconds
    }
    $saved = @()
    $index = 0
    foreach ($pageId in $order) {
        $index++
        $pageJson = [System.IO.File]::ReadAllText((Join-Path $ReportDefinitionFolder "pages\$pageId\page.json")) | ConvertFrom-Json
        $arguments = @{ pageId = $pageId; scale = $Scale; region = @{ x = 0; y = 0; width = 1280; height = 720 } }
        # Power BI Desktop limita cada captura a 30 s y la página puede seguir cargando datos
        # (una página a medio cargar produce una imagen mucho más pequeña). Se captura hasta que
        # dos imágenes consecutivas tienen casi el mismo tamaño (diferencia < 1 %).
        $result = $null
        $previousLength = 0
        $last = $null
        for ($attempt = 1; $attempt -le 8 -and -not $result; $attempt++) {
            try {
                $last = Invoke-PbiBridge -ProcessId $ProcessId -Method "report.snapshot.capture/v2" -Arguments $arguments -TimeoutMs 120000
                $length = $last.payload.Length
                if ($previousLength -gt 0 -and [math]::Abs($length - $previousLength) / $length -lt 0.01) { $result = $last }
                $previousLength = $length
            } catch {
                if ($attempt -eq 8 -and -not $last) { throw }
            }
            if (-not $result) { Start-Sleep -Seconds $SettleSeconds }
        }
        if (-not $result) {
            if (-not $last) { throw "No se ha podido capturar la página $pageId." }
            Write-Warning "La página $pageId no se estabilizó en 8 capturas; se guarda la última."
            $result = $last
        }
        $fileName = "{0:D2}_{1}.png" -f $index, $pageId
        $path = Join-Path $OutputFolder $fileName
        [System.IO.File]::WriteAllBytes($path, [Convert]::FromBase64String($result.payload))
        $saved += [pscustomobject]@{ page = $pageJson.displayName; file = $fileName; path = $path }
    }
    return $saved
}

Export-ModuleMember -Function Get-PbiDesktopInstall, Import-PbiLibraries, Invoke-PbiBridge, Test-PbiBridge,
    Get-PbiEnginePort, Find-PbiInstance, Open-PbiProject, Connect-PbiEngine, Open-PbiDaxConnection,
    Invoke-PbiDax, Read-PbiTmdl, Get-PbiValidationErrors, Save-PbiPageSnapshots
