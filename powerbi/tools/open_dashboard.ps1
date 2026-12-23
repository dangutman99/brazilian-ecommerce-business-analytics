# =============================================================================
# open_dashboard.ps1
# Abre el dashboard en Power BI Desktop, lo actualiza con las exportaciones locales y
# ejecuta la validación completa del modelo. Es el único paso necesario tras clonar.
#
#   1. Exportaciones: comprueba que existen y que son las validadas en la Fase 5 (SHA-256).
#   2. Modelo sin conexión: relee el TMDL y ejecuta la validación de TOM.
#   3. Abre el proyecto en Power BI Desktop (o reutiliza la ventana que ya lo tiene abierto).
#   4. Indica la ruta real de las exportaciones en el parámetro ExportsFolder (se escribe en
#      expressions.tmdl solo durante la apertura y se restaura el marcador al terminar de abrir)
#      y actualiza el modelo.
#   5. Comprueba cargas, relaciones, tabla de fechas y estado de las 102 medidas.
#   6. Ejecuta las validaciones VAL-01 a VAL-11 (DAXQueries/).
#   7. Escribe reports/powerbi_validation_report.md y reports/powerbi_validation_results.csv.
#
# Uso (desde cualquier carpeta):
#   powershell -ExecutionPolicy Bypass -File powerbi\tools\open_dashboard.ps1
#   ... -SkipValidation      solo abrir y actualizar
#   ... -CloseWhenDone       cerrar Power BI Desktop al terminar (sin guardar)
#   ... -RebuildExports      regenerar las exportaciones con src/sql_database.py si faltan
#   ... -Restart             si el proyecto ya está abierto, cerrarlo sin guardar y abrirlo de nuevo
#   ... -Screenshots         capturar las páginas en reports/figures/powerbi/ (Power BI Desktop Bridge)
# Devuelve 0 si todo es correcto y 1 si alguna comprobación falla.
# =============================================================================
param(
    [string]$ExportsFolder,
    [switch]$SkipValidation,
    [switch]$CloseWhenDone,
    [switch]$RebuildExports,
    [switch]$Restart,
    [switch]$Screenshots,
    [int]$TimeoutSeconds = 1800,
    [int]$OpenTimeoutSeconds = 420
)
$ErrorActionPreference = "Stop"
$started = Get-Date
$powerbiDir = Split-Path $PSScriptRoot -Parent
$repoDir = Split-Path $powerbiDir -Parent
$projectPath = Join-Path $powerbiDir "olist_dashboard.pbip"
$semanticDir = Join-Path $powerbiDir "olist_dashboard.SemanticModel"
$validationDir = Join-Path $powerbiDir "validation"
$reportsDir = Join-Path $repoDir "reports"
if (-not $ExportsFolder) { $ExportsFolder = Join-Path $repoDir "data\analytics\exports" }
$ExportsFolder = [System.IO.Path]::GetFullPath($ExportsFolder).TrimEnd("\")
$invariant = [System.Globalization.CultureInfo]::InvariantCulture

Import-Module (Join-Path $PSScriptRoot "PbiDesktop.psm1") -Force

function Write-Step([string]$message) { Write-Host ("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $message) }
function Format-Value($value) {
    if ($null -eq $value) { return "(blank)" }
    if ($value -is [double] -or $value -is [decimal] -or $value -is [single]) { return ([double]$value).ToString("0.##########", $invariant) }
    if ($value -is [datetime]) { return $value.ToString("yyyy-MM-dd HH:mm:ss", $invariant) }
    return [string]$value
}
function Escape-Md([string]$text) { return ($text -replace '\|', '\|') }

$results = [ordered]@{
    exports = @(); loads = @(); relationships = @(); measures = @(); structure = @(); validations = @()
    failures = New-Object System.Collections.Generic.List[string]
}

# -----------------------------------------------------------------------------
# 1. Exportaciones de la Fase 5
# -----------------------------------------------------------------------------
Write-Step "Comprobando las exportaciones en $ExportsFolder"
$expectedHashes = @{}
foreach ($line in Get-Content (Join-Path $validationDir "expected_exports.sha256")) {
    $parts = $line -split '\s+', 2
    $expectedHashes[$parts[1].Trim()] = $parts[0].ToLowerInvariant()
}
$missing = @($expectedHashes.Keys | Where-Object { -not (Test-Path (Join-Path $ExportsFolder $_)) })
if ($missing.Count -gt 0 -and $RebuildExports) {
    Write-Step "Faltan $($missing.Count) exportaciones: se regeneran con src/sql_database.py"
    $python = @((Join-Path $repoDir ".venv\Scripts\python.exe"), (Join-Path $env:LOCALAPPDATA "Programs\Python\Python313\python.exe")) |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $python) { throw "No se encuentra el intérprete de Python del proyecto." }
    $code = "import sys; from pathlib import Path; root = Path(r'$repoDir'); sys.path.insert(0, str(root)); " +
            "from src.sql_database import build_database, export_tables; conn, _ = build_database(root, fresh=True); " +
            "print(export_tables(conn, Path(r'$ExportsFolder')).to_string()); conn.close()"
    & $python -c $code
    if ($LASTEXITCODE -ne 0) { throw "La regeneración de las exportaciones ha fallado." }
    $missing = @($expectedHashes.Keys | Where-Object { -not (Test-Path (Join-Path $ExportsFolder $_)) })
}
if ($missing.Count -gt 0) {
    throw ("Faltan exportaciones: " + ($missing -join ", ") + ". Ejecute el script con -RebuildExports " +
           "(requiere data/processed/, generado por los notebooks de las fases 1-3).")
}
foreach ($file in ($expectedHashes.Keys | Sort-Object)) {
    $actual = (Get-FileHash -Algorithm SHA256 (Join-Path $ExportsFolder $file)).Hash.ToLowerInvariant()
    $ok = $actual -eq $expectedHashes[$file]
    $results.exports += [pscustomobject]@{ file = $file; ok = $ok }
    if (-not $ok) { $results.failures.Add("La exportación $file no coincide con la validada en la Fase 5") }
}

# -----------------------------------------------------------------------------
# 2. Modelo sin conexión
# -----------------------------------------------------------------------------
$install = Get-PbiDesktopInstall
Import-PbiLibraries -Install $install
Write-Step "Power BI Desktop $($install.Version) ($($install.Edition)). Leyendo el TMDL"
$offline = Read-PbiTmdl -DefinitionFolder (Join-Path $semanticDir "definition")
$offlineErrors = Get-PbiValidationErrors -Database $offline
if ($offlineErrors.Count -gt 0) { $results.failures.Add("Validación TOM sin conexión: " + ($offlineErrors -join "; ")) }

# -----------------------------------------------------------------------------
# 3-4. Abrir, indicar la carpeta de exportaciones y actualizar
# -----------------------------------------------------------------------------
# Se valida siempre una sesión nueva, abierta desde los archivos del proyecto. Reutilizar una
# ventana ya abierta (y recargarla con el Bridge) dejó Power BI Desktop bloqueado en pruebas.
$existing = Find-PbiInstance -ProjectPath $projectPath
if ($existing) {
    if (-not $Restart) {
        throw ("El proyecto ya está abierto en Power BI Desktop (PID $($existing.ProcessId)). Ciérrelo y vuelva a " +
               "ejecutar el script, o use -Restart para cerrarlo sin guardar y abrirlo de nuevo.")
    }
    Write-Step "Cerrando la ventana abierta (PID $($existing.ProcessId)) sin guardar (-Restart)"
    Get-CimInstance Win32_Process -Filter "ParentProcessId = $($existing.ProcessId)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Stop-Process -Id $existing.ProcessId -Force
    Start-Sleep -Seconds 20
}
# ExportsFolder: la ruta local se escribe en expressions.tmdl solo mientras Power BI Desktop abre el
# proyecto, y el marcador versionado se restaura en cuanto el modelo está cargado. Así el modelo y
# las consultas de Power Query de Desktop coinciden (cambiar solo el modelo hacía que Desktop
# ofreciera "aplicar cambios pendientes", que restauraría el marcador) y el archivo versionado no cambia.
$expressionsFile = Join-Path $semanticDir "definition\expressions.tmdl"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$originalExpressions = [System.IO.File]::ReadAllText($expressionsFile, $utf8NoBom)
$placeholder = [regex]::Match($originalExpressions, 'expression ExportsFolder = "([^"]*)"').Groups[1].Value
if (-not $placeholder) { throw "No se encuentra el parámetro ExportsFolder en expressions.tmdl." }
$sessionExpressions = $originalExpressions.Replace('"' + $placeholder + '"', '"' + $ExportsFolder + '"')
# Con poca memoria libre, Power BI Desktop puede quedarse parado en la pantalla de inicio. Si no
# termina de abrir en OpenTimeoutSeconds, se cierra la instancia lanzada y se reintenta una vez.
$instance = $null
for ($attempt = 1; $attempt -le 2 -and -not $instance; $attempt++) {
    Write-Step "Abriendo $projectPath (intento $attempt; ExportsFolder = $ExportsFolder durante la apertura)"
    $launchTime = Get-Date
    try {
        [System.IO.File]::WriteAllText($expressionsFile, $sessionExpressions, $utf8NoBom)
        $instance = Open-PbiProject -Install $install -ProjectPath $projectPath -TimeoutSeconds $OpenTimeoutSeconds
    }
    catch {
        Write-Step "Power BI Desktop no ha terminado de abrir: $($_.Exception.Message)"
        foreach ($process in @(Get-Process PBIDesktop -ErrorAction SilentlyContinue | Where-Object { $_.StartTime -ge $launchTime.AddSeconds(-5) })) {
            Get-CimInstance Win32_Process -Filter "ParentProcessId = $($process.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            Write-Step "Cerrada la instancia lanzada (PID $($process.Id))"
        }
        if ($attempt -eq 2) { throw "Power BI Desktop no ha podido abrir el proyecto en dos intentos." }
        Start-Sleep -Seconds 20
    }
    finally {
        # El archivo versionado recupera siempre el marcador, tanto si la apertura funciona como si falla
        [System.IO.File]::WriteAllText($expressionsFile, $originalExpressions, $utf8NoBom)
    }
}
Write-Step ("Power BI Desktop listo (PID {0}, motor en el puerto {1}); expressions.tmdl restaurado" -f $instance.ProcessId, $instance.Port)

$server = Connect-PbiEngine -Port $instance.Port
$database = $server.Databases[0]
$model = $database.Model
$parameterNow = $model.Expressions.Find("ExportsFolder").Expression
if (-not $parameterNow.StartsWith('"' + $ExportsFolder + '"')) {
    $results.failures.Add("ExportsFolder no apunta a la carpeta local en la sesión: $parameterNow")
}
Write-Step "Actualizando el modelo (15 CSV, tabla estática y tabla de medidas)"
$refreshStart = Get-Date
$refreshError = $null
try {
    $model.RequestRefresh([Microsoft.AnalysisServices.Tabular.RefreshType]::Full)
    $options = New-Object Microsoft.AnalysisServices.Tabular.SaveOptions
    $options.MaxParallelism = 2
    [void]$model.SaveChanges($options)
} catch {
    $exception = $_.Exception
    while ($exception.InnerException) { $exception = $exception.InnerException }
    $refreshError = $exception.Message
    $results.failures.Add("La actualización ha fallado: $refreshError")
}
$refreshSeconds = [int]((Get-Date) - $refreshStart).TotalSeconds
Write-Step "Actualización terminada en $refreshSeconds s$(if ($refreshError) { ' CON ERRORES' })"
$server.Disconnect()

if ($SkipValidation) {
    Write-Step "Validación omitida (-SkipValidation)."
    exit $(if ($results.failures.Count -eq 0) { 0 } else { 1 })
}

# -----------------------------------------------------------------------------
# 5. Estructura: cargas, relaciones, tabla de fechas y medidas
# -----------------------------------------------------------------------------
Write-Step "Comprobando cargas, relaciones y medidas"
$server = Connect-PbiEngine -Port $instance.Port
$model = $server.Databases[0].Model
$dax = Open-PbiDaxConnection -Port $instance.Port

$expectedLoads = Import-Csv (Join-Path $validationDir "expected_loads.csv")
$countQuery = "EVALUATE UNION (" + (($expectedLoads | ForEach-Object { "ROW ( ""table"", ""$($_.table)"", ""rows"", COUNTROWS ( '$($_.table)' ) )" }) -join ", ") + " )"
$counts = @{}
try { foreach ($row in (Invoke-PbiDax -Connection $dax -Query $countQuery)) { $counts[$row.table] = $row.rows } } catch { $results.failures.Add("Recuento de filas: $($_.Exception.Message)") }
foreach ($expected in $expectedLoads) {
    $table = $model.Tables.Find($expected.table)
    $partition = if ($table) { $table.Partitions[0] } else { $null }
    $loaded = $counts[$expected.table]
    $state = if ($partition) { [string]$partition.State } else { "missing" }
    $ok = $partition -and $state -eq "Ready" -and $null -ne $loaded -and [int64]$loaded -eq [int64]$expected.expected_rows
    $results.loads += [pscustomobject]@{
        table = $expected.table; source = $(if ($expected.source_file) { $expected.source_file } else { "(no CSV)" }); role = $expected.role
        expected_rows = [int64]$expected.expected_rows; loaded_rows = $loaded; state = $state
        refreshed = $(if ($partition) { $partition.RefreshedTime.ToLocalTime().ToString("yyyy-MM-dd HH:mm:ss", $invariant) } else { "" })
        error = $(if ($partition -and $partition.ErrorMessage) { $partition.ErrorMessage } else { "" }); ok = [bool]$ok
    }
    if (-not $ok) { $results.failures.Add("Carga de $($expected.table): estado $state, filas $loaded (esperadas $($expected.expected_rows))") }
}
$unexpected = @($model.Tables | Where-Object { ($expectedLoads.table) -notcontains $_.Name } | ForEach-Object Name)
$results.structure += [pscustomobject]@{ check = "Exactly 17 tables, none unexpected (no auto date/time tables)"; actual = "$($model.Tables.Count) tables; unexpected: $(if ($unexpected) { $unexpected -join ', ' } else { 'none' })"; ok = ($model.Tables.Count -eq 17 -and $unexpected.Count -eq 0) }
$timeIntelligence = $model.Annotations.Find("__PBI_TimeIntelligenceEnabled")
$results.structure += [pscustomobject]@{ check = "Auto date/time disabled"; actual = "__PBI_TimeIntelligenceEnabled = $(if ($timeIntelligence) { $timeIntelligence.Value } else { '(missing)' })"; ok = ($timeIntelligence -and $timeIntelligence.Value -eq "0") }
$results.structure += [pscustomobject]@{ check = "Model culture en-US"; actual = "culture = $($model.Culture); sourceQueryCulture = $($model.SourceQueryCulture)"; ok = ($model.Culture -eq "en-US") }
$dateTable = $model.Tables.Find("dim_date")
$dateKey = if ($dateTable) { $dateTable.Columns.Find("date_key") } else { $null }
$results.structure += [pscustomobject]@{ check = "dim_date marked as date table (dataCategory Time, key date_key)"; actual = "dataCategory = $($dateTable.DataCategory); date_key isKey = $($dateKey.IsKey); type = $($dateKey.DataType)"; ok = ($dateTable.DataCategory -eq "Time" -and $dateKey.IsKey -and [string]$dateKey.DataType -eq "DateTime") }
$parameterNow = $model.Expressions.Find("ExportsFolder").Expression
$results.structure += [pscustomobject]@{ check = "ExportsFolder points to the local exports"; actual = $ExportsFolder; ok = $parameterNow.StartsWith('"' + $ExportsFolder + '"') }
foreach ($item in $results.structure) { if (-not $item.ok) { $results.failures.Add("Estructura: $($item.check) -> $($item.actual)") } }

$approved = @(
    @("R1", "fact_orders", "purchase_date_key", "dim_date", "date_key"),
    @("R2", "fact_orders", "customer_unique_id", "dim_customer_person", "customer_unique_id"),
    @("R3", "fact_order_items", "order_id", "fact_orders", "order_id"),
    @("R4", "fact_payments", "order_id", "fact_orders", "order_id"),
    @("R5", "fact_reviews", "order_id", "fact_orders", "order_id"),
    @("R6", "fact_order_items", "product_id", "dim_product", "product_id"),
    @("R7", "fact_order_items", "seller_id", "dim_seller", "seller_id")
)
foreach ($spec in $approved) {
    $relationship = $model.Relationships | Where-Object {
        $_.FromTable.Name -eq $spec[1] -and $_.FromColumn.Name -eq $spec[2] -and $_.ToTable.Name -eq $spec[3] -and $_.ToColumn.Name -eq $spec[4] } | Select-Object -First 1
    $ok = $relationship -and $relationship.IsActive -and [string]$relationship.FromCardinality -eq "Many" -and
          [string]$relationship.ToCardinality -eq "One" -and [string]$relationship.CrossFilteringBehavior -eq "OneDirection" -and
          [string]$relationship.State -eq "Ready"
    $results.relationships += [pscustomobject]@{
        id = $spec[0]; from = "$($spec[1])[$($spec[2])]"; to = "$($spec[3])[$($spec[4])]"
        active = $(if ($relationship) { $relationship.IsActive } else { $false })
        cardinality = $(if ($relationship) { "$($relationship.FromCardinality):$($relationship.ToCardinality)" } else { "missing" })
        filter = $(if ($relationship) { [string]$relationship.CrossFilteringBehavior } else { "" })
        state = $(if ($relationship) { [string]$relationship.State } else { "missing" }); ok = [bool]$ok
    }
    if (-not $ok) { $results.failures.Add("Relación $($spec[0]) incorrecta o inexistente") }
}
if ($model.Relationships.Count -ne 7) { $results.failures.Add("El modelo tiene $($model.Relationships.Count) relaciones (se esperaban 7)") }

$measureTable = $model.Tables.Find("_Measures")
$displayFolder = "99 Display Labels"
foreach ($measure in $measureTable.Measures) {
    $ok = [string]$measure.State -eq "Ready" -and -not $measure.ErrorMessage -and $measure.DisplayFolder
    $results.measures += [pscustomobject]@{
        name = $measure.Name; folder = $measure.DisplayFolder; format = $(if ($measure.FormatString) { $measure.FormatString } else { "(text)" })
        state = [string]$measure.State; error = $(if ($measure.ErrorMessage) { $measure.ErrorMessage } else { "" }); ok = [bool]$ok
    }
    if (-not $ok) { $results.failures.Add("Medida '$($measure.Name)': estado $($measure.State) $($measure.ErrorMessage)") }
}
$kpiCount = @($measureTable.Measures | Where-Object { $_.DisplayFolder -ne $displayFolder }).Count
$displayCount = @($measureTable.Measures | Where-Object { $_.DisplayFolder -eq $displayFolder }).Count
if ($kpiCount -ne 106) { $results.failures.Add("Hay $kpiCount medidas KPI (se esperaban 106: 102 originales + 4 de la entrega 2)") }
$server.Disconnect()

# -----------------------------------------------------------------------------
# 6. Validaciones VAL-01 a VAL-11
# -----------------------------------------------------------------------------
$queryFiles = @(Get-ChildItem (Join-Path $semanticDir "DAXQueries") -Filter "VAL-*.dax" | Sort-Object Name) +
              @(Get-ChildItem (Join-Path $semanticDir "DAXQueries") -Filter "INT-*.dax" | Sort-Object Name)
foreach ($file in $queryFiles) {
    $name = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    Write-Step "Ejecutando $name"
    $queryStart = Get-Date
    $rows = @(); $errorText = ""
    try { $rows = @(Invoke-PbiDax -Connection $dax -Query ([System.IO.File]::ReadAllText($file.FullName))) } catch { $errorText = $_.Exception.Message }
    $okColumn = $rows.Count -gt 0 -and ($rows[0].PSObject.Properties.Name -contains "ok")
    $failed = @($rows | Where-Object { $okColumn -and $_.ok -ne $true })
    $ok = -not $errorText -and $okColumn -and $failed.Count -eq 0
    $results.validations += [pscustomobject]@{
        name = $name; rows = $rows; ok = $ok; error = $errorText; seconds = [math]::Round(((Get-Date) - $queryStart).TotalSeconds, 1)
        failed_rows = $failed.Count
    }
    if (-not $ok) { $results.failures.Add("$name no superada" + $(if ($errorText) { ": $errorText" } elseif (-not $okColumn) { ": sin columna ok o sin filas" } else { ": $($failed.Count) filas con ok = FALSE" })) }
}
$dax.Close()

$capturedPages = @()
if ($Screenshots) {
    Write-Step "Capturando las páginas del informe (Power BI Desktop Bridge)"
    try {
        $capturedPages = Save-PbiPageSnapshots -ProcessId $instance.ProcessId -ReportDefinitionFolder (Join-Path $powerbiDir "olist_dashboard.Report\definition") -OutputFolder (Join-Path $reportsDir "figures\powerbi")
    } catch { $results.failures.Add("Capturas: $($_.Exception.Message)") }
}

# -----------------------------------------------------------------------------
# 7. Informe
# -----------------------------------------------------------------------------
$finished = Get-Date
$allOk = $results.failures.Count -eq 0
New-Item -ItemType Directory -Force $reportsDir | Out-Null
$md = New-Object System.Collections.Generic.List[string]
$md.Add("# Validación del modelo de Power BI")
$md.Add("")
$md.Add("> Informe generado automáticamente por ``powerbi/tools/open_dashboard.ps1``. No editar a mano.")
$md.Add("")
$md.Add("| Elemento | Valor |")
$md.Add("|---|---|")
$md.Add("| Resultado | **$(if ($allOk) { 'TODAS LAS COMPROBACIONES SUPERADAS' } else { "$($results.failures.Count) COMPROBACIONES FALLIDAS" })** |")
$md.Add("| Fecha | $($started.ToString('yyyy-MM-dd HH:mm:ss', $invariant)) – $($finished.ToString('HH:mm:ss', $invariant)) ($([int]($finished - $started).TotalSeconds) s; actualización $refreshSeconds s) |")
$md.Add("| Power BI Desktop | $($install.Version) ($($install.Edition)) |")
$md.Add("| Proyecto | ``powerbi/olist_dashboard.pbip`` |")
$md.Add("| Exportaciones | ``data/analytics/exports`` ($(@($results.exports | Where-Object ok).Count)/$($results.exports.Count) idénticas a las validadas en la Fase 5) |")
$md.Add("")
if (-not $allOk) {
    $md.Add("## Fallos"); $md.Add("")
    foreach ($failure in $results.failures) { $md.Add("- $(Escape-Md $failure)") }
    $md.Add("")
}
$md.Add("## 1. Cargas ($(@($results.loads | Where-Object ok).Count)/$($results.loads.Count) correctas)")
$md.Add("")
$md.Add("| Tabla | Origen | Función | Filas esperadas | Filas cargadas | Estado | ok |")
$md.Add("|---|---|---|---:|---:|---|---|")
foreach ($load in $results.loads) { $md.Add("| ``$($load.table)`` | $($load.source) | $($load.role) | $($load.expected_rows.ToString('N0', $invariant)) | $(if ($null -ne $load.loaded_rows) { ([int64]$load.loaded_rows).ToString('N0', $invariant) } else { '—' }) | $($load.state)$(if ($load.error) { ': ' + (Escape-Md $load.error) }) | $(if ($load.ok) { 'OK' } else { 'FALLO' }) |") }
$md.Add("")
$md.Add("## 2. Estructura del modelo")
$md.Add("")
$md.Add("| Comprobación | Resultado | ok |"); $md.Add("|---|---|---|")
foreach ($item in $results.structure) { $md.Add("| $($item.check) | $(Escape-Md $item.actual) | $(if ($item.ok) { 'OK' } else { 'FALLO' }) |") }
$md.Add("")
$md.Add("## 3. Relaciones ($(@($results.relationships | Where-Object ok).Count)/7 correctas)")
$md.Add("")
$md.Add("| # | Desde (lado *) | Hacia (lado 1) | Activa | Cardinalidad | Filtro | Estado | ok |"); $md.Add("|---|---|---|---|---|---|---|---|")
foreach ($rel in $results.relationships) { $md.Add("| $($rel.id) | ``$($rel.from)`` | ``$($rel.to)`` | $($rel.active) | $($rel.cardinality) | $($rel.filter) | $($rel.state) | $(if ($rel.ok) { 'OK' } else { 'FALLO' }) |") }
$md.Add("")
$md.Add("## 4. Medidas ($(@($results.measures | Where-Object ok).Count)/$($results.measures.Count) sin errores: $kpiCount KPI y $displayCount de presentación)")
$md.Add("")
$md.Add("| Carpeta | Medidas | Sin errores |"); $md.Add("|---|---:|---:|")
foreach ($group in ($results.measures | Group-Object folder | Sort-Object Name)) { $md.Add("| $($group.Name) | $($group.Count) | $(@($group.Group | Where-Object ok).Count) |") }
$broken = @($results.measures | Where-Object { -not $_.ok })
if ($broken.Count -gt 0) {
    $md.Add(""); $md.Add("| Medida con error | Estado | Mensaje |"); $md.Add("|---|---|---|")
    foreach ($measure in $broken) { $md.Add("| ``$($measure.name)`` | $($measure.state) | $(Escape-Md $measure.error) |") }
}
$md.Add("")
$md.Add("## 5. Validaciones ($(@($results.validations | Where-Object ok).Count)/$($results.validations.Count) superadas)")
$md.Add("")
$md.Add("| Validación | Filas | Filas con ok = FALSE | Tiempo (s) | Resultado |"); $md.Add("|---|---:|---:|---:|---|")
foreach ($validation in $results.validations) { $md.Add("| $($validation.name) | $($validation.rows.Count) | $($validation.failed_rows) | $($validation.seconds.ToString('0.0', $invariant)) | $(if ($validation.ok) { 'SUPERADA' } else { 'FALLIDA' + $(if ($validation.error) { ': ' + (Escape-Md $validation.error) }) }) |") }
foreach ($validation in $results.validations) {
    $md.Add(""); $md.Add("### $($validation.name)"); $md.Add("")
    if ($validation.rows.Count -eq 0) { $md.Add("Sin filas. $(Escape-Md $validation.error)"); continue }
    $columns = @($validation.rows[0].PSObject.Properties.Name)
    $md.Add("| " + ($columns -join " | ") + " |")
    $md.Add("|" + (($columns | ForEach-Object { "---" }) -join "|") + "|")
    foreach ($row in $validation.rows) { $md.Add("| " + (($columns | ForEach-Object { Escape-Md (Format-Value $row.$_) }) -join " | ") + " |") }
}
$md.Add("")
if ($capturedPages.Count -gt 0) {
    $md.Add(""); $md.Add("## Capturas de las páginas"); $md.Add("")
    foreach ($shot in $capturedPages) { $md.Add("- $($shot.page): ``reports/figures/powerbi/$($shot.file)``") }
}
$md.Add("")
$md.Add("## 6. Integridad de las exportaciones (SHA-256 frente a la Fase 5)")
$md.Add("")
$md.Add("| Archivo | Idéntico |"); $md.Add("|---|---|")
foreach ($export in $results.exports) { $md.Add("| ``$($export.file)`` | $(if ($export.ok) { 'Sí' } else { 'NO' }) |") }
$reportPath = Join-Path $reportsDir "powerbi_validation_report.md"
[System.IO.File]::WriteAllText($reportPath, ($md -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))

$csvRows = foreach ($validation in $results.validations) {
    foreach ($row in $validation.rows) {
        [pscustomobject]@{ validation = $validation.name; ok = Format-Value $row.ok; values = (($row.PSObject.Properties | Where-Object Name -ne "ok" | ForEach-Object { "$($_.Name)=$(Format-Value $_.Value)" }) -join "; ") }
    }
}
$csvRows | Export-Csv -Path (Join-Path $reportsDir "powerbi_validation_results.csv") -NoTypeInformation -Encoding UTF8

Write-Step ("Resultado: {0}. Informe: {1}" -f $(if ($allOk) { "todas las comprobaciones superadas" } else { "$($results.failures.Count) fallos" }), $reportPath)
foreach ($failure in $results.failures) { Write-Host "  - $failure" }

if ($CloseWhenDone -and $instance.Launched) {
    $process = Get-Process -Id $instance.ProcessId -ErrorAction SilentlyContinue
    if ($process) { Stop-Process -Id $instance.ProcessId -Force }
    Write-Step "Power BI Desktop cerrado sin guardar (los datos actualizados no se versionan)."
}
exit $(if ($allOk) { 0 } else { 1 })
