# =====================================================================
# Script para iniciar el Microservicio de IA (Puerto 8001)
# =====================================================================

Write-Host "Iniciando MedDetect AI Vision Service en http://localhost:8001..." -ForegroundColor Magenta
$venvPath = "$PSScriptRoot\..\.venv\Scripts\Activate.ps1"

if (Test-Path $venvPath) {
    & $venvPath
}

Set-Location -Path "$PSScriptRoot\..\services\ai_service"
python -m uvicorn src.main:app --reload --host 0.0.0.0 --port 8001
