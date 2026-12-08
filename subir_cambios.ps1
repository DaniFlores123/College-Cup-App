# =====================================================================
#  College Cup - Compilar y subir cambios a GitHub
#  Uso (desde la terminal, en la carpeta del proyecto):
#     .\subir.bat "Descripción de los cambios"
#  Si no escribes una descripción, te la pedirá.
# =====================================================================
param([string]$mensaje)

Set-Location $PSScriptRoot

if (-not $mensaje) {
    $mensaje = Read-Host 'Describe brevemente los cambios'
}
if (-not $mensaje) {
    $mensaje = "Actualización $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
}

# ---------------------------------------------------------------- 1
Write-Host ''
Write-Host '1/3  Compilando la versión release (flutter build web --release)...' -ForegroundColor Cyan
flutter build web --release
if ($LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host 'La compilación falló. NO se subió nada a GitHub.' -ForegroundColor Red
    Write-Host 'Revisa el error de arriba, corrígelo y vuelve a intentarlo.' -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------- 2
Write-Host ''
Write-Host '2/3  Guardando los cambios (commit)...' -ForegroundColor Cyan
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) {
    Write-Host 'No hay cambios nuevos para subir.' -ForegroundColor Yellow
    exit 0
}
git commit -m "$mensaje"
if ($LASTEXITCODE -ne 0) {
    Write-Host 'No se pudo crear el commit.' -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------- 3
Write-Host ''
Write-Host '3/3  Subiendo a GitHub (git push)...' -ForegroundColor Cyan
git push
if ($LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host 'No se pudo subir a GitHub. Los cambios quedaron guardados en tu computadora;' -ForegroundColor Red
    Write-Host 'revisa tu conexión o tu sesión de GitHub y ejecuta:  git push' -ForegroundColor Red
    exit 1
}

Write-Host ''
Write-Host "Listo: cambios subidos a GitHub -> $mensaje" -ForegroundColor Green
