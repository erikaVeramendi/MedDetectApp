# =====================================================================
# Script para iniciar el Microservicio de Voz & NLP (Puerto 8002)
# =====================================================================

Write-Host "Iniciando MedDetect Voice & NLP Service en http://localhost:8002..." -ForegroundColor Yellow
$venvPath = "$PSScriptRoot\..\.venv\Scripts\Activate.ps1"

if (Test-Path $venvPath) {
    & $venvPath
}

Set-Location -Path "$PSScriptRoot\..\services\voice_service"
python -m uvicorn src.main:app --reload --host 0.0.0.0 --port 8002
