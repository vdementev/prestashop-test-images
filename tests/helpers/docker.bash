#!/usr/bin/env bash
# Docker / Docker Compose lifecycle helpers.

compose_up() {
    # Usage: compose_up "service1 service2 ..."
    docker compose -f "$COMPOSE_FILE" up -d --build $1
}

compose_stop() {
    docker compose -f "$COMPOSE_FILE" stop $1
}

compose_down() {
    docker compose -f "$COMPOSE_FILE" down --volumes --remove-orphans
}

get_container_id() {
    # Returns the container ID for a compose service.
    docker compose -f "$COMPOSE_FILE" ps -q "$1" 2>/dev/null
}

ensure_running() {
    # Start a service if it is not already running.
    local running
    running=$(docker compose -f "$COMPOSE_FILE" ps --status running -q "$1" 2>/dev/null || true)
    if [ -z "$running" ]; then
        docker compose -f "$COMPOSE_FILE" up -d "$1"
    fi
}

# ── Env-combo test helpers ────────────────────────────────────────────

_resolve_image() {
    # Resolve the image name for ps82-php84 from compose config.
    local img
    img=$(docker compose -f "$COMPOSE_FILE" images ps82-php84 --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | head -1)
    if [ -z "$img" ] || [ "$img" = ":" ]; then
        # Fallback: compose config --images
        img=$(docker compose -f "$COMPOSE_FILE" config --images 2>/dev/null | grep -i "ps82" | head -1)
    fi
    if [ -z "$img" ]; then
        img="prestashop-ps82-php84"
    fi
    echo "$img"
}

_resolve_network() {
    # Resolve the compose network name.
    docker compose -f "$COMPOSE_FILE" config --format json 2>/dev/null \
        | python3 -c "
import sys, json
cfg = json.load(sys.stdin)
nets = cfg.get('networks', {})
if nets:
    # The full network name includes the project prefix
    for name, val in nets.items():
        ext = val.get('name', '')
        if ext:
            print(ext)
        else:
            print(name)
        break
else:
    print('prestashop_test')
" 2>/dev/null || echo "prestashop_test"
}

env_test_run() {
    # Run a standalone container with custom env vars on the compose network.
    # Usage: env_test_run <container-name> [-e VAR=val ...] [--label ...]
    local name="$1"; shift
    local image
    image=$(_resolve_image)
    local network
    network=$(_resolve_network)

    docker run -d \
        --name "$name" \
        --network "$network" \
        -e PS_INSTALL_AUTO=1 \
        -e PS_ERASE_DB=1 \
        -e PS_INSTALL_DB=1 \
        -e DB_SERVER=mysql \
        -e DB_USER="$DB_USER" \
        -e DB_PASSWD="$DB_PASSWD" \
        -e DB_PREFIX=ps_ \
        -e ADMIN_MAIL="$ADMIN_MAIL" \
        -e ADMIN_PASSWD="$ADMIN_PASSWD" \
        -e PS_FOLDER_ADMIN=admin-dev \
        -P \
        "$@" \
        "$image"
}

env_test_port() {
    # Get the host-side published port for container port 80.
    docker port "$1" 80 2>/dev/null | head -1 | cut -d: -f2
}

env_test_cleanup() {
    for c in env-combo-a env-combo-b env-combo-c env-combo-d; do
        docker rm -f "$c" 2>/dev/null || true
    done
}
