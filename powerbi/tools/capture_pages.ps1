# =============================================================================
# capture_pages.ps1
# Captura las páginas del dashboard desde la ventana de Power BI Desktop que ya tiene el
# proyecto abierto y actualizado (abierta con open_dashboard.ps1).
#
#   -ReloadReport   recarga solo el informe (PBIR) desde disco antes de capturar, sin
#                   recargar el modelo ni perder los datos: sirve para iterar el diseño.
#   -OutputFolder   carpeta de salida (por defecto reports/figures/powerbi).
# =============================================================================
param(
    [switch]$ReloadReport,
    [string]$OutputFolder,
    [double]$Scale = 1.5
)
$ErrorActionPreference = "Stop"
$powerbiDir = Split-Path $PSScriptRoot -Parent
$repoDir = Split-Path $powerbiDir -Parent
$projectPath = Join-Path $powerbiDir "olist_dashboard.pbip"
if (-not $OutputFolder) { $OutputFolder = Join-Path $repoDir "reports\figures\powerbi" }
Import-Module (Join-Path $PSScriptRoot "PbiDesktop.psm1") -Force

$instance = Find-PbiInstance -ProjectPath $projectPath
if (-not $instance) { throw "El proyecto no está abierto en Power BI Desktop. Ejecute antes open_dashboard.ps1." }
if ($ReloadReport) {
    Write-Host "Recargando el informe (sin recargar el modelo)..."
    [void](Invoke-PbiBridge -ProcessId $instance.ProcessId -Method "file.reload/v1" -Arguments @{ reloadModelDefinition = $false } -TimeoutMs 120000)
    Start-Sleep -Seconds 8
}
$saved = Save-PbiPageSnapshots -ProcessId $instance.ProcessId -ReportDefinitionFolder (Join-Path $powerbiDir "olist_dashboard.Report\definition") -OutputFolder $OutputFolder -Scale $Scale
foreach ($item in $saved) { Write-Host ("{0,-40} {1}" -f $item.page, $item.path) }
