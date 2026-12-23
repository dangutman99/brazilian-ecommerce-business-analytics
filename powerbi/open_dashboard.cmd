@echo off
rem Abre el dashboard en Power BI Desktop, lo actualiza y valida el modelo.
rem Equivale a: powershell -ExecutionPolicy Bypass -File tools\open_dashboard.ps1 [opciones]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\open_dashboard.ps1" %*
echo.
pause
