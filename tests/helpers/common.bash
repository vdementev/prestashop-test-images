#!/usr/bin/env bash
# Common variables and BATS library loading for all test files.

PROJECT_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
COMPOSE_FILE="${PROJECT_ROOT}/docker-compose.test.yml"

# Service → expected PHP major.minor
declare -gA SERVICE_PHP_VERSION=(
    [ps80-php80]="8.0"
    [ps81-php80]="8.0"
    [ps82-php80]="8.0"
    [ps82-php84]="8.4"
)

# Service → expected PrestaShop version
declare -gA SERVICE_PS_VERSION=(
    [ps80-php80]="8.0.5"
    [ps81-php80]="8.1.7"
    [ps82-php80]="8.2.4"
    [ps82-php84]="8.2.4"
)

# Compose env defaults (from x-presta-env anchor)
ADMIN_MAIL="test@presta.com"
ADMIN_PASSWD="test_presta_33"
PS_FOLDER_ADMIN="admin-dev"
DB_USER="root"
DB_PASSWD="local_test"

# Primary test target
PS82_PHP84_SERVICE="ps82-php84"

# All active (uncommented) services in docker-compose.test.yml
ACTIVE_SERVICES=("ps80-php80" "ps81-php80" "ps82-php80" "ps82-php84")

# Load BATS assertion libraries
load "${PROJECT_ROOT}/tests/bats/bats-support/load"
load "${PROJECT_ROOT}/tests/bats/bats-assert/load"
