#!/usr/bin/env bats
# Build tests — verify all active images build successfully.

setup() {
    load 'helpers/common'
    load 'helpers/docker'
}

@test "build ps80-php80 image" {
    run docker compose -f "$COMPOSE_FILE" build ps80-php80
    assert_success
}

@test "build ps81-php80 image" {
    run docker compose -f "$COMPOSE_FILE" build ps81-php80
    assert_success
}

@test "build ps82-php80 image" {
    run docker compose -f "$COMPOSE_FILE" build ps82-php80
    assert_success
}

@test "build ps82-php84 image" {
    run docker compose -f "$COMPOSE_FILE" build ps82-php84
    assert_success
}
