#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../tests"

export GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
export REDIS_URL="${REDIS_URL:?REDIS_URL is required}"
export DATABASE_BASE_URL="${DATABASE_BASE_URL:?DATABASE_BASE_URL is required}"
export ADMIN_PASSWORD="${ADMIN_PASSWORD:?ADMIN_PASSWORD is required}"

[ -d node_modules ] || npm ci --no-audit --no-fund

echo "Running API integration tests against $GATEWAY_URL"
node --test --test-concurrency=1 e2e.test.js

if node -e "require.resolve('playwright')" 2>/dev/null; then
    echo "Running browser tests"
    node --test --test-concurrency=1 ui.test.js
else
    echo "Browser tests skipped: Playwright is not installed"
fi