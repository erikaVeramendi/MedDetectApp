# =====================================================================
# Script para configurar el entorno virtual de Python para MedDetect
# =====================================================================

Write-Host "Configurando entorno virtual Python para MedDetect..." -ForegroundColor Cyan
Set-Location -Path "$PSScriptRoot\.."

if (-not (Test-Path ".venv")) {
    Write-Host "Creando entorno virtual .venv..." -ForegroundColor Yellow
    python -m venv .venv
}

$activateScript = ".venv\Scripts\Activate.ps1"
if (Test-Path $activateScript) {
    Write-Host "Activando entorno virtual..." -ForegroundColor Green
    & $activateScript
    
    Write-Host "Actualizando pip..." -ForegroundColor Green
    python -m pip install --upgrade pip

    Write-Host "Instalando dependencias de Core API..." -ForegroundColor Green
    pip install -r services\core_api\requirements.txt

    Write-Host "Instalando dependencias de AI Service..." -ForegroundColor Green
    pip install -r services\ai_service\requirements.txt

    Write-Host "Instalando dependencias de Voice Service..." -ForegroundColor Green
    pip install -r services\voice_service\requirements.txt

    Write-Host "¡Entorno configurado exitosamente!" -ForegroundColor Green
} else {
    Write-Error "No se pudo encontrar el script de activación de .venv"
}
