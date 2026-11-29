#!/usr/bin/env sh
# Starts PostgreSQL with the demo schema/data and runs the engine.
# Usage: ./scripts/run-demo.sh          (run)
#        ./scripts/run-demo.sh --reset  (recreate the database first)
set -e
# Keep Git Bash on Windows from rewriting container paths
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."

if [ "$1" = "--reset" ]; then
    docker compose down -v
fi

docker compose up -d --wait
docker compose exec -T db psql -U rule_engine -d rule_engine -v ON_ERROR_STOP=1 \
    -f /docker-entrypoint-initdb.d/05_run_demo.sql
