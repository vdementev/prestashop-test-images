#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BATS="${SCRIPT_DIR}/bats/bats-core/bin/bats"

# Verify bats is available
if [ ! -x "$BATS" ]; then
    echo "Error: bats-core not found. Run: git submodule update --init --recursive"
    exit 1
fi

# Optional: accept a glob pattern or file name to run a subset
FILTER="${1:-}"

cleanup() {
    echo "==> Cleaning up Docker resources..."
    docker compose -f "$PROJECT_DIR/docker-compose.test.yml" down --volumes --remove-orphans 2>/dev/null || true
    for c in env-combo-a env-combo-b env-combo-c env-combo-d; do
        docker rm -f "$c" 2>/dev/null || true
    done
    playwright-cli close 2>/dev/null || true
}
trap cleanup EXIT

echo "==> Running BATS test suite"

if [ -n "$FILTER" ]; then
    "$BATS" --timing "${SCRIPT_DIR}/${FILTER}"
else
    # Run all test files in order (they share Docker state across files)
    "$BATS" --timing \
        "${SCRIPT_DIR}/01_build.bats" \
        "${SCRIPT_DIR}/02_launch.bats" \
        "${SCRIPT_DIR}/03_versions.bats" \
        "${SCRIPT_DIR}/04_backoffice.bats" \
        "${SCRIPT_DIR}/05_restart.bats" \
        "${SCRIPT_DIR}/06_env_combos.bats"
fi
