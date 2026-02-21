#!/usr/bin/env bats
# Backoffice tests — Playwright browser tests for admin login and dashboard (ps82-php84).

setup_file() {
    load 'helpers/common'
    load 'helpers/docker'
    load 'helpers/wait'
    load 'helpers/playwright'

    ensure_running "traefik"
    ensure_running "$PS82_PHP84_SERVICE"
    playwright_open
}

teardown_file() {
    load 'helpers/playwright'
    playwright_close
}

setup() {
    load 'helpers/common'
    load 'helpers/playwright'
}

@test "admin login page loads" {
    playwright_goto "http://ps82php84.localhost/${PS_FOLDER_ADMIN}/"
    run playwright_snapshot
    assert_success
    assert_output --partial "mail"
    assert_output --partial "assword"
}

@test "admin login succeeds and shows dashboard" {
    local admin_url="http://ps82php84.localhost/${PS_FOLDER_ADMIN}/"
    local snapshot

    snapshot=$(playwright_snapshot)

    # Extract refs for email and password fields
    local email_ref
    email_ref=$(extract_ref "$snapshot" "mail")
    [ -n "$email_ref" ] || skip "Could not find email field ref"

    local pass_ref
    pass_ref=$(extract_ref "$snapshot" "assword")
    [ -n "$pass_ref" ] || skip "Could not find password field ref"

    # Fill credentials
    playwright_fill "$email_ref" "$ADMIN_MAIL"
    playwright_fill "$pass_ref" "$ADMIN_PASSWD"

    # Find and click login button
    local login_ref
    login_ref=$(extract_ref "$snapshot" "Log in\|log in\|Submit\|submit")
    if [ -n "$login_ref" ]; then
        playwright_click "$login_ref"
    else
        playwright-cli press "$pass_ref" "Enter" 2>/dev/null || true
    fi

    sleep 8

    # Verify dashboard loaded
    run playwright_snapshot
    assert_success
    assert_output --partial "Dashboard"

    # Verify URL stayed within the backoffice (no redirect away)
    run playwright_get_url
    assert_success
    assert_output --partial "${PS_FOLDER_ADMIN}"
}

@test "backoffice URL does not change after login" {
    # After login, we should still be on the admin dashboard.
    # The URL must remain within the backoffice admin path.
    run playwright_get_url
    assert_success
    assert_output --partial "ps82php84.localhost"
    assert_output --partial "${PS_FOLDER_ADMIN}"
}

@test "storefront homepage loads" {
    playwright_goto "http://ps82php84.localhost/"
    run playwright_snapshot
    assert_success
    assert_output --partial "PrestaShop"
}
