#!/usr/bin/env bats
# Version checks — PHP and PrestaShop versions match build args (ps82-php84).

setup_file() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'

    ensure_running "$PS82_PHP84_SERVICE"
    wait_for_healthy "$PS82_PHP84_SERVICE" 360
}

setup() {
    load 'helpers/common'
    load 'helpers/docker'
    CONTAINER=$(get_container_id "$PS82_PHP84_SERVICE")
}

@test "PHP version is 8.4.x" {
    run docker exec "$CONTAINER" php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;'
    assert_success
    assert_output "8.4"
}

@test "PS_VERSION env var is 8.2.4" {
    run docker exec "$CONTAINER" printenv PS_VERSION
    assert_success
    assert_output "8.2.4"
}

@test "PrestaShop files version matches 8.2.4" {
    # PS 8.x stores version in src/Core/Version.php; PS 1.7.x in config/settings.inc.php
    # BusyBox grep has no -P, so use grep -o + sed to extract version
    run docker exec "$CONTAINER" \
        sh -c "grep -o \"VERSION = '[^']*'\" /var/www/html/src/Core/Version.php 2>/dev/null | head -1 | sed \"s/VERSION = '//;s/'//\" || echo unknown"
    assert_success
    assert_output --partial "8.2.4"
}

@test "Nginx process is running" {
    run docker exec "$CONTAINER" sh -c 'pidof nginx >/dev/null 2>&1 && echo ok'
    assert_success
    assert_output "ok"
}

@test "PHP-FPM process is running" {
    run docker exec "$CONTAINER" sh -c 'pidof php-fpm >/dev/null 2>&1 && echo ok'
    assert_success
    assert_output "ok"
}

@test "healthcheck endpoint returns pong" {
    run docker exec "$CONTAINER" curl -sf http://localhost/ping
    assert_success
    assert_output "pong"
}
