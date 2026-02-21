#!/usr/bin/env bash
# Health-check polling helpers.

wait_for_healthy() {
    # Wait for a compose service to reach "healthy" state.
    # Usage: wait_for_healthy <service> [timeout_seconds]
    local service="$1"
    local timeout="${2:-360}"
    local elapsed=0
    local interval=5

    while [ "$elapsed" -lt "$timeout" ]; do
        local health
        health=$(docker compose -f "$COMPOSE_FILE" ps "$service" \
            --format '{{.Health}}' 2>/dev/null || echo "unknown")
        if [ "$health" = "healthy" ]; then
            return 0
        fi
        sleep "$interval"
        elapsed=$((elapsed + interval))
    done
    echo "Timed out waiting for $service to become healthy after ${timeout}s" >&2
    docker compose -f "$COMPOSE_FILE" logs --tail 30 "$service" >&2 || true
    return 1
}

wait_for_container_healthy() {
    # Wait for a container (by name) to reach "healthy" state.
    # Usage: wait_for_container_healthy <container> [timeout_seconds]
    local container="$1"
    local timeout="${2:-360}"
    local elapsed=0
    local interval=5

    while [ "$elapsed" -lt "$timeout" ]; do
        local health
        health=$(docker inspect --format '{{.State.Health.Status}}' "$container" 2>/dev/null || echo "unknown")
        if [ "$health" = "healthy" ]; then
            return 0
        fi
        sleep "$interval"
        elapsed=$((elapsed + interval))
    done
    echo "Timed out waiting for container $container after ${timeout}s" >&2
    docker logs --tail 30 "$container" >&2 || true
    return 1
}

wait_for_http() {
    # Poll a URL until it returns HTTP 200.
    # Usage: wait_for_http <url> [host_header] [timeout_seconds]
    local url="$1"
    local host_header="${2:-}"
    local timeout="${3:-60}"
    local elapsed=0

    local curl_args=(-sf -o /dev/null -w '%{http_code}')
    [ -n "$host_header" ] && curl_args+=(-H "Host: ${host_header}")

    while [ "$elapsed" -lt "$timeout" ]; do
        local code
        code=$(curl "${curl_args[@]}" "$url" 2>/dev/null || echo "000")
        if [ "$code" = "200" ]; then
            return 0
        fi
        sleep 3
        elapsed=$((elapsed + 3))
    done
    return 1
}
