# Runs all tests. Backend tests need Docker (Testcontainers PostgreSQL).
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location "$root/app"; flutter analyze; flutter test; Pop-Location
Push-Location "$root/backend"; ./mvnw -B verify; Pop-Location
