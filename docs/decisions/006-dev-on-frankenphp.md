# 006: Development Runs on FrankenPHP, Like Production

## Context
Development ran on `php:<minor>-cli-trixie` with `php artisan serve`; production ran on FrankenPHP (Caddy and PHP in one process, [004](004-stack-choices.md)). Those are two different PHP builds (FrankenPHP's PHP is thread-safe, the `php` image's is not, so every extension is compiled twice) and two different web servers. A difference between them would only show in production. The goal is fewer moving parts: one image, one server, one PHP build.

## Decision
* **One base image.** `.devcontainer/Dockerfile` starts from `dunglas/frankenphp:1-php<minor>-trixie`, the image of the production `Dockerfile`, with the same extensions plus pcov for coverage. The tests, Pest's type coverage, PHPStan and `task dev` all run on the production PHP build.
* **The same server.** `task dev` starts `frankenphp run --config /etc/caddy/Caddyfile`, the Caddyfile that ships in the image and that production uses, with `SERVER_NAME=localhost` (set in `docker-compose.yml`, [008](008-local-https.md)). No Caddyfile of our own, so there is nothing that can differ.
* **The kits' dev script.** The starters' `dev` Composer script runs `php artisan dev`, whose `server` process is `php artisan serve`. `init` registers FrankenPHP under that name in `AppServiceProvider` (`DevCommands::register`, the framework's own hook, which replaces the default) and fails if it cannot.
* **Classic mode in both.** No Octane worker in development either ([004](004-stack-choices.md)): a change in `app/` is visible on the next request.
* **The production image is started in CI.** The smoke test and the project's CI start the image, request `/up` (Laravel through FrankenPHP) and `/robots.txt` (a static file from Caddy), as the unprivileged user. A build alone does not show a missing extension or a permission problem.
* **PHP version.** Written in both Dockerfiles and changed by hand; CI checks that they match ([004](004-stack-choices.md)).
