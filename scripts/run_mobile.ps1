# =====================================================================
# Script para iniciar MedDetect Flutter (Aplicación Móvil Nativa)
# =====================================================================
param(
    [string]$HostIp = ""
)

Write-Host "Iniciando MedDetect Flutter Móvil (compartiendo backend con MedDetect Web)..." -ForegroundColor Cyan
Set-Location -Path "$PSScriptRoot\..\clients\meddetect_mobile"

if ($HostIp -ne "") {
    flutter run --dart-define="MEDDETECT_HOST=$HostIp"
} else {
    flutter run
}
