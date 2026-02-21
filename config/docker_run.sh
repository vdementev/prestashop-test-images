#!/bin/bash
set -euo pipefail

# ── Validate required variables ─────────────────────────────────────
if [ "${PS_INSTALL_AUTO}" = "1" ] && [ "${DB_SERVER}" = "localhost" ]; then
    echo >&2 "error: PS_INSTALL_AUTO=1 but DB_SERVER is not set"
    exit 1
fi

# ── Wait for MySQL ──────────────────────────────────────────────────
if [ "${DB_SERVER}" != "localhost" ] && [ "${PS_INSTALL_AUTO}" = "1" ]; then
    until mysql --skip-ssl -h "$DB_SERVER" -P "${DB_PORT}" -u "$DB_USER" -p"$DB_PASSWD" -e "status" >/dev/null 2>&1; do
        echo "* Waiting for MySQL at ${DB_SERVER}:${DB_PORT}..."
        sleep 3
    done
    echo "* MySQL is available"
fi

# ── Install PrestaShop if not already configured ────────────────────
if [ ! -f /var/www/html/config/settings.inc.php ] && \
   [ ! -f /var/www/html/app/config/parameters.php ] && \
   [ ! -f /var/www/html/app/config/parameters.yml ] && \
   [ ! -f /var/www/html/install.lock ]; then

    echo "* Setting up install lock..."
    touch /var/www/html/install.lock

    # Copy defines_custom.inc.php
    if [ -f /tmp/defines_custom.inc.php ]; then
        cp /tmp/defines_custom.inc.php /var/www/html/config/defines_custom.inc.php
        chown www-data:www-data /var/www/html/config/defines_custom.inc.php
    fi

    # Run pre-install scripts if any
    if [ -d /tmp/pre-install-scripts/ ]; then
        echo "* Running pre-install script(s)..."
        for i in /tmp/pre-install-scripts/*; do
            [ -x "$i" ] && "$i"
        done
    fi

    # Rename install folder
    if [ "${PS_FOLDER_INSTALL}" != "install" ] && [ -d /var/www/html/install ]; then
        echo "* Renaming install folder to ${PS_FOLDER_INSTALL}..."
        mv /var/www/html/install /var/www/html/${PS_FOLDER_INSTALL}
    fi

    # Rename admin folder
    if [ "${PS_FOLDER_ADMIN}" != "admin" ] && [ -d /var/www/html/admin ]; then
        echo "* Renaming admin folder to ${PS_FOLDER_ADMIN}..."
        mv /var/www/html/admin /var/www/html/${PS_FOLDER_ADMIN}
    fi

    # Erase database
    if [ "${PS_ERASE_DB}" = "1" ]; then
        echo "* Dropping database ${DB_NAME}..."
        mysql --skip-ssl -h "$DB_SERVER" -P "${DB_PORT}" -u "$DB_USER" -p"$DB_PASSWD" \
            -e "DROP DATABASE IF EXISTS \`${DB_NAME}\`;"
    fi

    # Create database
    if [ "${PS_INSTALL_DB}" = "1" ]; then
        echo "* Creating database ${DB_NAME}..."
        mysql --skip-ssl -h "$DB_SERVER" -P "${DB_PORT}" -u "$DB_USER" -p"$DB_PASSWD" \
            -e "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`;"
    fi

    # Auto-install
    if [ "${PS_INSTALL_AUTO}" = "1" ]; then
        echo "* Installing PrestaShop, this may take a while..."

        if [ "${PS_DOMAIN}" = "localhost" ]; then
            export PS_DOMAIN=$(hostname -i)
        fi

        echo "* Launching the installer script..."
        if runuser -g www-data -u www-data -- php -d memory_limit=-1 \
            /var/www/html/${PS_FOLDER_INSTALL}/index_cli.php \
            --domain="$PS_DOMAIN" \
            --db_server="${DB_SERVER}:${DB_PORT}" \
            --db_name="$DB_NAME" \
            --db_user="$DB_USER" \
            --db_password="$DB_PASSWD" \
            --prefix="${DB_PREFIX}" \
            --firstname="John" \
            --lastname="Doe" \
            --password="$ADMIN_PASSWD" \
            --email="$ADMIN_MAIL" \
            --language="${PS_LANGUAGE}" \
            --country="${PS_COUNTRY}" \
            --all_languages="${PS_ALL_LANGUAGES}" \
            --newsletter=0 \
            --send_email=0 \
            --ssl="${PS_ENABLE_SSL}"; then

            echo "* Installation successful, removing install folder..."
            rm -rf /var/www/html/${PS_FOLDER_INSTALL}
        else
            echo >&2 "warning: PrestaShop installation failed"
        fi
    fi

    # Disable admin URL tokens
    if [ "${PS_DISABLE_TOKEN}" = "1" ]; then
        echo "* Disabling admin security tokens..."
        mysql --skip-ssl -h "$DB_SERVER" -P "${DB_PORT}" -u "$DB_USER" -p"$DB_PASSWD" "$DB_NAME" \
            -e "UPDATE ${DB_PREFIX}configuration SET value = 0 WHERE name = 'PS_TOKEN_ENABLE';"
    fi

    # Run post-install scripts if any
    if [ -d /tmp/post-install-scripts/ ]; then
        echo "* Running post-install script(s)..."
        for i in /tmp/post-install-scripts/*; do
            [ -x "$i" ] && "$i"
        done
    fi

    echo "* Setup completed, removing lock file..."
    rm -f /var/www/html/install.lock

elif [ ! -f /var/www/html/config/settings.inc.php ] && \
     [ ! -f /var/www/html/app/config/parameters.php ] && \
     [ ! -f /var/www/html/app/config/parameters.yml ] && \
     [ -f /var/www/html/install.lock ]; then

    echo "* Another setup is currently running, waiting..."
    sleep 10
    exit 42

else
    echo "* PrestaShop already installed"

    # Remove install folder if it still exists (security hardening)
    if [ -d /var/www/html/${PS_FOLDER_INSTALL} ]; then
        echo "* Removing leftover install folder..."
        rm -rf /var/www/html/${PS_FOLDER_INSTALL}
    fi
    if [ "${PS_FOLDER_INSTALL}" != "install" ] && [ -d /var/www/html/install ]; then
        echo "* Removing leftover install folder..."
        rm -rf /var/www/html/install
    fi
fi

# ── Enable demo mode ────────────────────────────────────────────────
if [ "${PS_DEMO_MODE}" != "0" ]; then
    echo "* Enabling demo mode..."
    sed -i "s/define('_PS_MODE_DEMO_', false);/define('_PS_MODE_DEMO_', true);/g" \
        /var/www/html/config/defines.inc.php
fi

# ── Start services ──────────────────────────────────────────────────
echo "* Starting PHP-FPM and Nginx..."
php-fpm
exec nginx -g 'daemon off;'
