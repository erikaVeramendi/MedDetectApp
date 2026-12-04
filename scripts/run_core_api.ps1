# =====================================================================
# Script para iniciar el Backend Core API (FastAPI - Puerto 8000)
# Con autocreación de base de datos y tablas en PostgreSQL
# =====================================================================

Write-Host "Iniciando MedDetect Core API (PostgreSQL) en http://localhost:8000..." -ForegroundColor Green
$venvPath = "$PSScriptRoot\..\.venv\Scripts\Activate.ps1"

if (Test-Path $venvPath) {
    & $venvPath
} else {
    Write-Warning "Entorno virtual .venv no encontrado. Ejecutando con Python global..."
}

Set-Location -Path "$PSScriptRoot\..\services\core_api"
python init_postgres.py
python -m uvicorn src.main:app --reload --host 0.0.0.0 --port 8000
