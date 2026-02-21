#!/usr/bin/env bats
# Launch tests — containers start, healthcheck passes, frontpage returns 200.

setup_file() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'

    # Start infrastructure
    compose_up "mysql traefik"
    wait_for_healthy "mysql" 60

    # Start all PS services in parallel (each has a unique DB_NAME)
    compose_up "ps80-php80 ps81-php80 ps82-php80 ps82-php84"
}

teardown_file() {
    load 'helpers/common'
    load 'helpers/docker'
    # Stop non-primary services; keep ps82-php84 + mysql + traefik for later tests
    compose_stop "ps80-php80 ps81-php80 ps82-php80"
}

setup() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'
}

# ── Healthcheck tests ────────────────────────────────────────────────

@test "ps80-php80 reaches healthy state" {
    wait_for_healthy "ps80-php80" 360
}

@test "ps81-php80 reaches healthy state" {
    wait_for_healthy "ps81-php80" 360
}

@test "ps82-php80 reaches healthy state" {
    wait_for_healthy "ps82-php80" 360
}

@test "ps82-php84 reaches healthy state" {
    wait_for_healthy "ps82-php84" 360
}

# ── Frontpage HTTP 200 tests (via Traefik, with retry) ────────────────

@test "ps80-php80 frontpage returns HTTP 200" {
    wait_for_http "http://127.0.0.1/" "ps80php80.localhost" 30
}

@test "ps81-php80 frontpage returns HTTP 200" {
    wait_for_http "http://127.0.0.1/" "ps81php80.localhost" 30
}

@test "ps82-php80 frontpage returns HTTP 200" {
    wait_for_http "http://127.0.0.1/" "ps82php80.localhost" 30
}

@test "ps82-php84 frontpage returns HTTP 200" {
    wait_for_http "http://127.0.0.1/" "ps82php84.localhost" 30
}
