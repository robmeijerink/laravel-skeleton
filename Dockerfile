# syntax=docker/dockerfile:1

# Production image: FrankenPHP (Caddy + PHP in one process), classic mode (no Octane worker, so no
# state leaks between requests). The PHP minor must match .devcontainer/Dockerfile; Dependabot bumps both.
FROM dunglas/frankenphp:1-php8.5-trixie AS base
# redis stays on 6.3 for now: phpredis 6.4.0 does not build with install-php-extensions 2.13.4
# (docs/decisions/010-phpredis-6-3.md); remove the constraint when the installer's next release builds it.
RUN install-php-extensions pdo_pgsql intl zip bcmath pcntl "redis-^6.3" opcache
WORKDIR /app

# Build stage: Pun and Bun live only here. The frontend build can call artisan (e.g. route
# generators in the Vite plugins), so it runs after `pun install`.
FROM base AS build
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && rm -rf /var/lib/apt/lists/*
# Pun installs the packages; the installer verifies the SHA-256 checksum (docs/decisions/005-pun.md)
RUN curl -fsSL https://punphp.com/install | PUN_INSTALL=/usr/local sh
COPY --from=oven/bun:latest /usr/local/bin/bun /usr/local/bin/bun
COPY composer.json composer.lock ./
# Copies, not hardlinks: the package store is in a cache mount, another filesystem
ENV PUN_CACHE_DIR=/root/.cache/pun PUN_LINK_MODE=copy
RUN --mount=type=cache,target=/root/.cache/pun \
    pun install --no-dev --no-scripts --no-autoloader
COPY package.json bun.lock* ./
RUN --mount=type=cache,target=/root/.bun/install/cache \
    if [ -f package.json ]; then bun install --frozen-lockfile; fi
COPY . .
# A throwaway key and env: the build must not need real secrets, and none end up in the image
ENV APP_ENV=production APP_KEY=base64:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
RUN pun composer dump-autoload --optimize --no-dev --classmap-authoritative \
    && if [ -f package.json ]; then bun run build; fi \
    && rm -rf node_modules \
    # The runtime user (www-data) must read every file. A checkout can hold files only its owner can
    # read: on macOS bind mounts, `sed -i` in the container (as `task init` does) leaves them at 0600
    && chmod -R a+rX .

# Runtime stage: no Pun, no Bun, non-root.
FROM base AS runtime
RUN cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
# The image never changes after the build, so OPcache does not check the files again, and it gets room for
# the compiled code of a Laravel app with its packages (docs/decisions/009-production-defaults.md)
RUN printf 'opcache.validate_timestamps=0\nopcache.memory_consumption=256\nopcache.interned_strings_buffer=32\nopcache.max_accelerated_files=20000\n' > "$PHP_INI_DIR/conf.d/zz-opcache.ini"
COPY --from=build /app /app
# Listen on an unprivileged port so the process can run as www-data (Caddy needs write access to /data and /config)
ENV SERVER_NAME=:8080
# An ingress or load balancer in front ends TLS: trust its X-Forwarded-* headers, so Laravel sees https and
# the client address (config/trustedproxy.php reads this; set it to the address range of the ingress to be stricter)
ENV TRUSTED_PROXIES=*
# Logs go to stderr, where `docker logs` and `kubectl logs` read them
ENV LOG_CHANNEL=stderr
# No admin API on localhost:2019: an image that never changes has nothing to reload
ENV CADDY_GLOBAL_OPTIONS='admin off'
# Vite file names contain a hash, so a browser may keep /build/ for a year. The image's Caddyfile has a hook for this.
ENV CADDY_SERVER_EXTRA_DIRECTIVES='header /build/* Cache-Control "public, max-age=31536000, immutable"'
# public/storage is linked here because www-data cannot write to public/ and so cannot run `php artisan storage:link`
RUN mkdir -p storage/app/public storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && ln -sfn /app/storage/app/public public/storage \
    && chown -R www-data:www-data storage bootstrap/cache /data/caddy /config/caddy
USER www-data
EXPOSE 8080
# Laravel's built-in health route; the image has no curl, so PHP does the request
HEALTHCHECK --interval=30s --timeout=3s --start-period=15s --retries=3 \
    CMD php -r 'exit(@file_get_contents("http://127.0.0.1:8080/up") === false ? 1 : 0);'
