#!/usr/bin/env bats
# Environment variable combination tests (ps82-php84 image).

setup_file() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'

    ensure_running "mysql"
    ensure_running "traefik"

    # Start env-combo containers A, B, C in parallel (different DB_NAME each)
    env_test_run "env-combo-a" \
        -e PS_DEV_MODE=1 \
        -e PS_DEMO_MODE=1 \
        -e PS_DISABLE_TOKEN=1 \
        -e DB_NAME=ps_env_a

    env_test_run "env-combo-b" \
        -e PS_FOLDER_ADMIN=custom-admin \
        -e DB_NAME=ps_env_b

    env_test_run "env-combo-c" \
        -e PS_LANGUAGE=fr \
        -e PS_COUNTRY=FR \
        -e DB_NAME=ps_env_c

    # Wait for all three to become healthy
    wait_for_container_healthy "env-combo-a" 360
    wait_for_container_healthy "env-combo-b" 360
    wait_for_container_healthy "env-combo-c" 360
}

teardown_file() {
    load 'helpers/common'
    load 'helpers/docker'
    env_test_cleanup
}

setup() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'
}

# ── Sub-group A: PS_DEV_MODE=1, PS_DEMO_MODE=1, PS_DISABLE_TOKEN=1 ──

@test "env-combo-A: container is healthy" {
    run docker inspect --format '{{.State.Health.Status}}' env-combo-a
    assert_success
    assert_output "healthy"
}

@test "env-combo-A: demo mode is enabled in defines.inc.php" {
    run docker exec env-combo-a \
        grep "_PS_MODE_DEMO_', true" /var/www/html/config/defines.inc.php
    assert_success
}

@test "env-combo-A: dev mode env var is set" {
    run docker exec env-combo-a printenv PS_DEV_MODE
    assert_success
    assert_output "1"
}

@test "env-combo-A: defines_custom.inc.php exists with dev mode" {
    run docker exec env-combo-a \
        cat /var/www/html/config/defines_custom.inc.php
    assert_success
    assert_output --partial "_PS_MODE_DEV_"
}

@test "env-combo-A: PS_TOKEN_ENABLE is 0 in database" {
    run docker exec env-combo-a \
        sh -c "mysql --skip-ssl -h mysql -u root -plocal_test ps_env_a \
        -N -e \"SELECT value FROM ps_configuration WHERE name='PS_TOKEN_ENABLE';\" 2>/dev/null"
    assert_success
    assert_output "0"
}

# ── Sub-group B: PS_FOLDER_ADMIN=custom-admin ────────────────────────

@test "env-combo-B: container is healthy" {
    run docker inspect --format '{{.State.Health.Status}}' env-combo-b
    assert_success
    assert_output "healthy"
}

@test "env-combo-B: custom-admin folder exists" {
    run docker exec env-combo-b test -d /var/www/html/custom-admin
    assert_success
}

@test "env-combo-B: default admin folder does not exist" {
    run docker exec env-combo-b test -d /var/www/html/admin
    assert_failure
}

@test "env-combo-B: admin login page accessible at /custom-admin/" {
    local port
    port=$(env_test_port "env-combo-b")
    run curl -sf -o /dev/null -w '%{http_code}' \
        "http://127.0.0.1:${port}/custom-admin/"
    assert_output --regexp '^(200|302)$'
}

# ── Sub-group C: PS_LANGUAGE=fr, PS_COUNTRY=FR ───────────────────────

@test "env-combo-C: container is healthy" {
    run docker inspect --format '{{.State.Health.Status}}' env-combo-c
    assert_success
    assert_output "healthy"
}

@test "env-combo-C: default language is French" {
    run docker exec env-combo-c \
        sh -c "mysql --skip-ssl -h mysql -u root -plocal_test ps_env_c \
        -N -e \"SELECT iso_code FROM ps_lang WHERE id_lang = (SELECT value FROM ps_configuration WHERE name='PS_LANG_DEFAULT');\" 2>/dev/null"
    assert_success
    assert_output "fr"
}

@test "env-combo-C: default country is France" {
    run docker exec env-combo-c \
        sh -c "mysql --skip-ssl -h mysql -u root -plocal_test ps_env_c \
        -N -e \"SELECT iso_code FROM ps_country WHERE id_country = (SELECT value FROM ps_configuration WHERE name='PS_COUNTRY_DEFAULT');\" 2>/dev/null"
    assert_success
    assert_output "FR"
}

# ── Sub-group D: PS_ERASE_DB=1 re-install ────────────────────────────

@test "env-combo-D: initial install succeeds" {
    env_test_run "env-combo-d" \
        -e PS_ERASE_DB=1 \
        -e DB_NAME=ps_env_d
    wait_for_container_healthy "env-combo-d" 360
}

@test "env-combo-D: wipe config and restart triggers re-install" {
    docker exec env-combo-d rm -f \
        /var/www/html/config/settings.inc.php \
        /var/www/html/app/config/parameters.php \
        /var/www/html/app/config/parameters.yml \
        /var/www/html/install.lock
    run docker restart env-combo-d
    assert_success
    wait_for_container_healthy "env-combo-d" 360
}

@test "env-combo-D: frontpage returns HTTP 200 after re-install" {
    local port
    port=$(env_test_port "env-combo-d")
    run curl -sf -o /dev/null -w '%{http_code}' \
        "http://127.0.0.1:${port}/"
    assert_success
    assert_output "200"
}
