# syntax=docker/dockerfile:1

# Dev image for the app and (as base) for the agent sandbox. The same FrankenPHP image as production
# (Dockerfile), so the tests, the tools and `task dev` run on the PHP build and the web server that
# production uses (docs/decisions/006-dev-on-frankenphp.md).
# The PHP minor is the one thing that is pinned (see docs/decisions/004-stack-choices.md): the newest
# PHP minor is often not supported by extensions and packages for months, so a floating tag breaks.
# Change it by hand, here and in Dockerfile (CI checks that they match). Everything else (Composer,
# Bun, Pun, the installer) is unpinned and follows the latest release on `task build:dev`.
FROM dunglas/frankenphp:1-php8.5-trixie

# curl: Pun's installer; git/unzip: Composer; rsync: `task init`; postgresql-client: `artisan db` and dumps
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates git unzip rsync postgresql-client \
    && rm -rf /var/lib/apt/lists/*

# The extensions of the production image (redis is used when you opt in to Redis); pcov measures code
# coverage for `task test -- --coverage` and only in this dev image, never in production
RUN install-php-extensions pdo_pgsql intl zip bcmath pcntl redis opcache pcov

# The official development settings, as production starts from php.ini-production (docs/decisions/009-production-defaults.md).
# Without a php.ini PHP uses its built-in defaults, which among other things fill $_ENV (variables_order EGPCS)
# where both official files do not.
RUN cp "$PHP_INI_DIR/php.ini-development" "$PHP_INI_DIR/php.ini"

# Pest's type coverage runs PHPStan inside the PHP process, and the CLI default of 128M is too little
RUN echo "memory_limit=1G" > "$PHP_INI_DIR/conf.d/zz-memory.ini"

# An edit to a PHP file shows on the next request: OPcache checks the file timestamps every time instead of every 2 seconds
RUN echo "opcache.revalidate_freq=0" > "$PHP_INI_DIR/conf.d/zz-opcache.ini"

# Composer only runs the Laravel installer (`laravel new` calls it); Pun installs the packages, runs the
# Composer scripts and formats, lints and analyses the code (docs/decisions/005-pun.md)
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
# This Pun installs the packages of a fresh clone (vendor/ is empty). The checks run the project's own
# locked Pun from vendor/bin, which Dependabot updates. The installer verifies the SHA-256 checksum.
RUN curl -fsSL https://punphp.com/install | PUN_INSTALL=/usr/local sh
# Pun calls git; the project is a bind mount owned by your user, and the container runs as root, so
# git would print a "dubious ownership" warning on every `task check`
RUN git config --system --add safe.directory /app
# Bun replaces Node and pnpm: it runs Vite and installs the frontend packages
COPY --from=oven/bun:latest /usr/local/bin/bun /usr/local/bin/bun
RUN ln -s /usr/local/bin/bun /usr/local/bin/bunx

ENV COMPOSER_HOME=/composer \
    COMPOSER_ALLOW_SUPERUSER=1 \
    PATH=/composer/vendor/bin:$PATH
# api.github.com answers 504 on unauthenticated zipball downloads often enough to break installs;
# without the API Composer downloads the archives from github.com, which is not rate limited.
# Always the newest installer (the Laravel starter kits come with it).
RUN composer config --global use-github-api false \
    && composer global require laravel/installer --no-interaction && composer clear-cache

WORKDIR /app
