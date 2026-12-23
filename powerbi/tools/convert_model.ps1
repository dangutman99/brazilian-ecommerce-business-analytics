# =============================================================================
# convert_model.ps1
# Convierte la definición TMSL (JSON) que genera build_pbip.py en la carpeta TMDL del
# proyecto, con el serializador oficial de Power BI Desktop, y valida el resultado:
#   1. Deserializa el TMSL en modo Power BI (falla si hay propiedades o referencias inválidas).
#   2. Ejecuta la validación del modelo de TOM (Model.Validate).
#   3. Escribe el TMDL y lo vuelve a leer (falla si alguna referencia no se resuelve).
# Lo invoca build_pbip.py; no hace falta ejecutarlo a mano.
# =============================================================================
param(
    [Parameter(Mandatory)][string]$BimPath,
    [Parameter(Mandatory)][string]$OutputFolder,
    [Parameter(Mandatory)][string]$SummaryPath
)
$ErrorActionPreference = "Stop"
Import-Module (Join-Path $PSScriptRoot "PbiDesktop.psm1") -Force
$install = Get-PbiDesktopInstall
Import-PbiLibraries -Install $install

$json = [System.IO.File]::ReadAllText($BimPath, [System.Text.Encoding]::UTF8)
# El tipo CompatibilityMode vive en un ensamblado dependiente: se obtiene de la firma del método
$deserialize = [Microsoft.AnalysisServices.Tabular.JsonSerializer].GetMethod("DeserializeDatabase")
$modeType = $deserialize.GetParameters()[2].ParameterType
$database = $deserialize.Invoke($null, @($json, $null, [Enum]::Parse($modeType, "PowerBI")))

$errors = Get-PbiValidationErrors -Database $database
if ($errors.Count -gt 0) {
    Write-Error ("El modelo no supera la validación de TOM:`n" + ($errors -join "`n"))
}

# La carpeta definition/ es salida generada: se reemplaza entera
$resolvedOutput = [System.IO.Path]::GetFullPath($OutputFolder)
if (-not $resolvedOutput.EndsWith("\olist_dashboard.SemanticModel\definition")) {
    Write-Error "Carpeta de salida inesperada: $resolvedOutput"
}
if (Test-Path $resolvedOutput) { Remove-Item $resolvedOutput -Recurse -Force }
[Microsoft.AnalysisServices.Tabular.TmdlSerializer]::SerializeDatabaseToFolder($database, $resolvedOutput)

$roundTrip = Read-PbiTmdl -DefinitionFolder $resolvedOutput
$model = $roundTrip.Model
$summary = [ordered]@{
    desktop_version   = $install.Version
    tables            = $model.Tables.Count
    columns           = ($model.Tables | ForEach-Object { $_.Columns.Count } | Measure-Object -Sum).Sum
    measures          = ($model.Tables | ForEach-Object { $_.Measures.Count } | Measure-Object -Sum).Sum
    relationships     = $model.Relationships.Count
    expressions       = $model.Expressions.Count
    m_partitions      = @($model.Tables | ForEach-Object { $_.Partitions } | Where-Object { $_.SourceType -eq "M" }).Count
    validation_errors = $errors.Count
    roundtrip         = "OK"
}
if ($summary.tables -ne $database.Model.Tables.Count -or $summary.relationships -ne $database.Model.Relationships.Count) {
    Write-Error "El TMDL releído no coincide con el modelo generado."
}
[System.IO.File]::WriteAllText($SummaryPath, ($summary | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
