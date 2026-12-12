# Starts PostgreSQL + backend with Docker Compose and waits for health UP.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
docker compose -f "$root/infra/docker-compose.yml" --env-file "$root/infra/.env" up -d --build --wait
Invoke-RestMethod http://localhost:8080/actuator/health
