# Checks the toolchain and fetches dependencies. Usage: ./scripts/bootstrap.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
java -version
flutter --version
docker --version
if (-not (Test-Path "$root/infra/.env")) {
    Copy-Item "$root/infra/.env.example" "$root/infra/.env"
    Write-Host 'Created infra/.env: set DB_PASSWORD before running.'
}
Push-Location "$root/app"; flutter pub get; Pop-Location
Push-Location "$root/backend"; ./mvnw -B -q dependency:resolve; Pop-Location
