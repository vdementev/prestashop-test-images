#!/usr/bin/env bats
# Restart resilience — container restarts cleanly without re-installing PrestaShop.

setup_file() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'

    ensure_running "$PS82_PHP84_SERVICE"
}

setup() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'
}

@test "docker restart succeeds" {
    local container
    container=$(get_container_id "$PS82_PHP84_SERVICE")
    run docker restart "$container"
    assert_success
}

@test "container is healthy after restart" {
    wait_for_healthy "$PS82_PHP84_SERVICE" 120
}

@test "frontpage returns HTTP 200 after restart" {
    run curl -sf -o /dev/null -w '%{http_code}' \
        -H 'Host: ps82php84.localhost' http://127.0.0.1/
    assert_success
    assert_output "200"
}

@test "entrypoint detects existing installation (no re-install)" {
    local container
    container=$(get_container_id "$PS82_PHP84_SERVICE")
    run docker logs "$container" --tail 50
    assert_success
    assert_output --partial "PrestaShop already installed"
}

@test "Nginx is running after restart" {
    local container
    container=$(get_container_id "$PS82_PHP84_SERVICE")
    run docker exec "$container" sh -c 'pidof nginx >/dev/null 2>&1 && echo ok'
    assert_success
    assert_output "ok"
}

@test "PHP-FPM is running after restart" {
    local container
    container=$(get_container_id "$PS82_PHP84_SERVICE")
    run docker exec "$container" sh -c 'pidof php-fpm >/dev/null 2>&1 && echo ok'
    assert_success
    assert_output "ok"
}
