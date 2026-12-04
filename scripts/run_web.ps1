# =====================================================================
# Script para iniciar el Frontend Flutter Web en Microsoft Edge
# =====================================================================

Write-Host "Iniciando MedDetect Web en Microsoft Edge..." -ForegroundColor Cyan
Set-Location -Path "$PSScriptRoot\..\clients\meddetect_web"

flutter run -d edge --web-port 3000
