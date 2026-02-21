#!/usr/bin/env bash
# Playwright-cli wrapper functions for BATS tests.
# The playwright-cli skill controls a real Chromium browser via CLI commands.
# `playwright-cli snapshot` writes a YAML file and returns metadata pointing to it.

PLAYWRIGHT_SESSION=""

playwright_open() {
    # Open a new browser session.
    playwright-cli open "about:blank" 2>/dev/null
    PLAYWRIGHT_SESSION="active"
    sleep 2
}

playwright_close() {
    if [ "$PLAYWRIGHT_SESSION" = "active" ]; then
        playwright-cli close 2>/dev/null || true
        PLAYWRIGHT_SESSION=""
    fi
}

playwright_goto() {
    # Navigate to a URL. Usage: playwright_goto <url>
    playwright-cli goto "$1" 2>/dev/null
    sleep 3
}

playwright_snapshot() {
    # Take a snapshot and return the actual YAML accessibility tree content.
    # playwright-cli snapshot outputs metadata with a path to the YAML file.
    local meta
    meta=$(playwright-cli snapshot 2>/dev/null)
    # Extract the .yml file path from the metadata
    local yml_path
    yml_path=$(echo "$meta" | grep -oP '\.playwright-cli/page-[^\)]+\.yml' | head -1)
    if [ -n "$yml_path" ] && [ -f "$PROJECT_ROOT/$yml_path" ]; then
        cat "$PROJECT_ROOT/$yml_path"
    elif [ -n "$yml_path" ] && [ -f "$yml_path" ]; then
        cat "$yml_path"
    else
        # Fallback: return the raw metadata
        echo "$meta"
    fi
}

playwright_fill() {
    # Fill a form field. Usage: playwright_fill <ref> <value>
    playwright-cli fill "$1" "$2" 2>/dev/null
}

playwright_click() {
    # Click an element. Usage: playwright_click <ref>
    playwright-cli click "$1" 2>/dev/null
}

extract_ref() {
    # Extract element ref from a snapshot by accessible name pattern.
    # Usage: extract_ref "$snapshot_text" "pattern"
    # Example: extract_ref "$snap" 'textbox "Email"'
    local snapshot="$1"
    local pattern="$2"
    echo "$snapshot" | grep -i "$pattern" | grep -oP '\[ref=\K[^\]]+' | head -1
}

playwright_get_url() {
    # Return the current page URL via JavaScript evaluation.
    playwright-cli eval "window.location.href" 2>/dev/null
}
