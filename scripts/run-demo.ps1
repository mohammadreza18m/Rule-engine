# Starts PostgreSQL with the demo schema/data and runs the engine.
# Usage: .\scripts\run-demo.ps1          (run)
#        .\scripts\run-demo.ps1 -Reset   (recreate the database first)
param([switch]$Reset)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

if ($Reset) {
    docker compose down -v
}

docker compose up -d --wait
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

docker compose exec -T db psql -U rule_engine -d rule_engine -v ON_ERROR_STOP=1 `
    -f /docker-entrypoint-initdb.d/05_run_demo.sql
exit $LASTEXITCODE
