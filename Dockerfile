# ── Build args (before FROM so they're available to all stages) ──────
ARG PHP_VERSION=8.2
ARG PS_VERSION=8.2.4

# ── Stage 1: Extract PrestaShop from local release ──────────────────
FROM alpine:3.23 AS extractor

ARG PS_VERSION
COPY releases/prestashop_${PS_VERSION}.zip /tmp/prestashop.zip

RUN apk add --no-cache unzip \
    && mkdir -p /tmp/prestashop-release /tmp/prestashop-staging \
    && unzip -q /tmp/prestashop.zip -d /tmp/prestashop-release \
    && if [ -f /tmp/prestashop-release/prestashop.zip ]; then \
           unzip -q /tmp/prestashop-release/prestashop.zip -d /tmp/prestashop-staging; \
       else \
           cp -a /tmp/prestashop-release/. /tmp/prestashop-staging/; \
       fi \
    && rm -rf /tmp/prestashop.zip /tmp/prestashop-release

# ── Stage 2: Runtime ────────────────────────────────────────────────
ARG PHP_VERSION
ARG PS_VERSION
FROM dementev/php-fpm-with-ext:${PHP_VERSION}-fpm

# Propagate PS_VERSION and set default environment variables
ARG PS_VERSION
ENV PS_VERSION=${PS_VERSION} \
    PS_DOMAIN="localhost" \
    DB_SERVER="localhost" \
    DB_PORT=3306 \
    DB_NAME=prestashop \
    DB_USER=root \
    DB_PASSWD=admin \
    DB_PREFIX=ps_ \
    ADMIN_MAIL=demo@prestashop.com \
    ADMIN_PASSWD=prestashop_demo \
    PS_LANGUAGE=en \
    PS_COUNTRY=GB \
    PS_ALL_LANGUAGES=0 \
    PS_INSTALL_AUTO=0 \
    PS_ERASE_DB=0 \
    PS_INSTALL_DB=0 \
    PS_DEV_MODE=0 \
    PS_HOST_MODE=0 \
    PS_DEMO_MODE=0 \
    PS_ENABLE_SSL=0 \
    PS_DISABLE_TOKEN=0 \
    PS_FOLDER_ADMIN=admin-dev \
    PS_FOLDER_INSTALL=install

USER root

RUN set -eux; \
    apk update; \
    apk upgrade; \
    apk add \
    bash \
    # we have mysql-client in parent image
    # mysql-client \
    nginx \
    tzdata \
    util-linux; \
    rm -rf /var/cache/apk/*; \
    rm -rf /root/.cache; \
    rm -rf /tmp/*
RUN set -eux; \
    # Nginx: forward logs to container stdout/stderr
    ln -sf /dev/stdout /var/log/nginx/access.log; \
    ln -sf /dev/stderr /var/log/nginx/error.log; \
    rm -f /etc/nginx/http.d/default.conf;

# Bake PrestaShop files directly into the webroot
COPY --from=extractor --chown=www-data:www-data \
    /tmp/prestashop-staging /var/www/html


# Configuration files (ordered by change frequency: least → most)
COPY config/nginx.conf            /etc/nginx/nginx.conf
COPY config/php-fpm.conf          /usr/local/etc/php-fpm.d/zz-docker.conf
COPY config/php.ini               /usr/local/etc/php/conf.d/99-prestashop.ini
COPY config/defines_custom.inc.php /tmp/defines_custom.inc.php
COPY --chmod=755 config/docker_run.sh /docker_run.sh

WORKDIR /var/www/html

# Strip PHP-FPM directives unsupported by older PHP versions
RUN set -eux; \
    PHP_VER=$(php -r "echo PHP_VERSION_ID;"); \
    if [ "$PHP_VER" -lt 70300 ]; then \
        sed -i '/decorate_workers_output/d' /usr/local/etc/php-fpm.d/zz-docker.conf; \
    fi; \
    chown -R www-data:www-data /var/www/html; \
    # Runtime dirs for nginx & php-fpm (entrypoint runs as root)
    mkdir -p /run/nginx /var/log/nginx /run/php

EXPOSE 80
STOPSIGNAL SIGTERM

HEALTHCHECK --interval=5s --timeout=3s --start-period=300s --retries=3 \
    CMD curl -sf http://localhost/ping -o /dev/null || exit 1

ENTRYPOINT ["/docker_run.sh"]
