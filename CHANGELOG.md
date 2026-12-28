# Changelog

## 0.5.1 - 2026-12-28

`task init -- --filament` installs again, and the cache volume is named for what it holds.

- The shared volume `php_composer` is now `pun_cache`, mounted at `/pun-cache` (it is Pun's `PUN_CACHE_DIR` itself, no `pun` folder inside), and the sandbox's `agent_composer_cache` is `agent_pun_cache`, at `/home/agent/.cache/pun`. Both start empty once and fill again with the next install. Docker keeps the old volumes: `docker volume rm php_composer` removes the shared one, and `docker volume ls` shows the sandbox's, `<project>_devcontainer_agent_composer_cache`. `COMPOSER_HOME` stays, because Pun reads the global config from it like Composer does.
- openspout 4.33.1 (2026-12-24) has the fix for the security advisory (PKSA-fzw3-cjhk-3239) and the advisory lists it as patched, so `pun require filament/filament` resolves without ignoring anything. The smoke test of 2026-12-28 installed Filament 5.12.7 with it.
- The Filament job of the smoke test no longer has `continue-on-error`: all seven variants must pass for a release again. [011](docs/decisions/011-filament-variant-may-fail.md) is closed, and the README no longer says that `--filament` does not install.

## 0.5.0 - 2026-12-23

Composer is gone from the images: Pun does everything, including creating the project.

- `task init` runs the Laravel installer with `pun x laravel/installer new ...` (Pun 0.5.0 or later: it can `create-project` and takes a starter kit's default branch, as Composer does), after `punx update laravel/installer`, instead of a global Composer install.
- The dev image has no Composer. `/usr/local/bin/composer` is a small script (`.devcontainer/composer`) that hands the installer's calls (`create-project`, `run`, `remove`, `require`, `update`) and the starter kits' `composer install` to Pun. `unzip`, the global installer, the GitHub API setting and the Composer environment variables are gone with it.
- PHPStan is no longer constrained below 2.4: `pest-plugin-type-coverage` 5.1.2 supports it ([007](docs/decisions/007-phpstan-below-2-4.md) is closed).
- `init` stops with a message when the dev image has a Pun older than 0.5.0: Docker reuses the layer that installs Pun from an earlier build of the image, so run `task build:dev` and then `task init` again.
- The `redis` extension stays on 6.3 (`redis-^6.3`) in both images: phpredis 6.4.0 (2026-12-22) does not build with `install-php-extensions` 2.13.4, so a build without cached layers failed ([010](docs/decisions/010-phpredis-6-3.md)).
- Known issue: `task init -- --filament` does not install, because every `openspout` 4.x that Filament requires has a security advisory (PKSA-fzw3-cjhk-3239, 2026-12-23). The advisory is not ignored; the Filament job of the smoke test is allowed to fail until it installs again, which must be true at the next release ([011](docs/decisions/011-filament-variant-may-fail.md)).
- The shared volume is still called `php_composer`; it now holds Pun's package store and the installs of `pun x`.

## 0.4.2 - 2026-12-15

Fix `task init` with Pun 0.4.12.

- `init` removes Pint, Larastan and Rector with `pun remove --dev`. Pun 0.4.12 (2026-12-14) no longer removes a package from `require-dev` without `--dev`, so `init` failed for every stack. The weekly smoke test found it; the images install the newest Pun, which is why a Pun release can break the template without a commit.

## 0.4.1 - 2026-12-07

Fixes for the 0.4.0 production image and its notes.

- The image links `public/storage` to `storage/app/public` when it is built. The README told you to run `php artisan storage:link`, which the non-root user cannot do: `public/` belongs to root.
- The Kubernetes notes list the directories to mount for a read-only filesystem, and the Files note mounts `storage/app` instead of `storage`: a volume on `storage` hides the directories the image creates.
- ADR 004 no longer tells a project that adopts Octane to turn the Caddy admin endpoint off: `octane:reload` and `octane:status` need it.
- The smoke test and the project's CI check the effective Caddy configuration for the admin endpoint (the log), not one address, and check the `public/storage` link. The smoke test removes its PHP test file when it fails.

## 0.4.0 - 2026-12-05

Development serves HTTPS with HTTP/2 and HTTP/3, runs on the same PHP settings as production, and the production image gets defaults for running behind an ingress.

### Development

- `task dev` serves `https://localhost` (HTTP/1.1, HTTP/2 and HTTP/3 on port 443) instead of `http://localhost:8000`, with a certificate from Caddy's own local CA ([008](docs/decisions/008-local-https.md)). Run `task trust` once to trust it; the CA is shared by all projects and valid for ten years.
- `init` sets `APP_URL=https://localhost`.
- Claude Code is not allowed to run `task trust`, because it changes the trusted certificates of your system.
- The dev image uses `php.ini-development`, like production uses `php.ini-production`: without a `php.ini` development filled `$_ENV` (`variables_order=EGPCS`) and production did not.
- In development an edit to a PHP file shows on the next request (`opcache.revalidate_freq=0`) instead of within two seconds.

### Production image

Production still serves plain HTTP on 8080 behind an ingress or load balancer that ends TLS.

- The image trusts the proxy in front of it: `init` writes `config/trustedproxy.php` (reads `TRUSTED_PROXIES`) and the image sets `TRUSTED_PROXIES=*`, so Laravel sees `https` and the client address behind an ingress. Narrow it with the same variable ([009](docs/decisions/009-production-defaults.md)).
- The image logs to stderr (`LOG_CHANNEL=stderr`), turns off OPcache's file checks with a larger cache, and serves `/build/` with a one-year `Cache-Control`.
- Caddy's admin endpoint on `localhost:2019` is off (`admin off`).
- The READMEs describe running the image on Kubernetes (probes, workers, threads, read-only filesystem, replicas) and point to the steps for adopting Octane's worker mode per project (ADR 004). The deploy notes mention `storage:link`.
- `.dockerignore` skips `storage/inertia-devtools`, which the dev server creates as root: on Linux `task build` could no longer read it after `task dev`.

### CI

- The smoke test starts the development server after `init` and checks `https://localhost/up` (HTTP/2, HTTP/3 advertised), Vite and the exported certificate.
- The smoke test and the project's CI assert these production defaults.

## 0.3.0 - 2026-12-04

Pun runs the Composer scripts, and development runs on FrankenPHP like production. Composer stays only for the Laravel installer.

- `task check`, the sandbox, CI and `task dev` run the scripts with `pun composer run` (Pun 0.4.6 or later; `init` requires it).
- `task composer` is gone: run a script with `task pun -- composer run <script>`.
- Development runs on the production image: `.devcontainer/Dockerfile` starts from `dunglas/frankenphp` like `Dockerfile`, and `task dev` starts FrankenPHP with the image's Caddyfile instead of `php artisan serve` ([006](docs/decisions/006-dev-on-frankenphp.md)). `init` registers FrankenPHP as the `server` process of `php artisan dev`.
- The PHP version is changed by hand in both Dockerfiles: Dependabot cannot read the FrankenPHP tag, and CI checks that they match.
- The smoke test and the project's CI start the production image and request `/up` and a static file.
- PHPStan stays below 2.4 for now: 2.4.0 breaks `pest-plugin-type-coverage` 5.1.1 and with it `task init` ([007](docs/decisions/007-phpstan-below-2-4.md)).
- Existing projects: `task pun -- update shipfastlabs/pun` for Pun 0.4.6, then apply the changes to `Taskfile.yaml`, `.devcontainer/` and `.github/workflows/ci.yml`.

## 0.2.0 - 2026-11-24

[Pun](https://punphp.com) replaces Pint, Rector, Larastan and most of Composer.

- `task check` runs `pun check --fix`: formatting with Pint's Laravel rules, Rector's dead-code, code-quality, type-declaration and PHP sets, and analysis at PHPStan level max with Larastan's checks, all from one `pun.toml`. CI runs `pun check`, which changes nothing. Code of the starter kit that fails the analysis is recorded once in `pun-baseline.toml`.
- Pun installs the PHP packages in `task init`, CI, the agent sandbox and the production build. Add one with `task pun -- require <pkg>`. Composer stays for the Laravel installer, the Composer scripts and Dependabot.
- Each project locks its own Pun in `composer.lock`, so a new Pun arrives as a Dependabot PR.
- The starter kits' `lint`, `lint:check` and `types:check` scripts call Pun, so `composer test` keeps working.
- Claude Code asks before `task pun -- require`, `update` and `x`.
- Fix: the production image answered every request with a 500 when built from a Mac, because files that `task init` edits were readable only by their owner.
- Fix: when an agent ran `task init`, the type and code coverage markers were not set.
- The release workflow waits until the smoke test of the tagged commit has passed.

## 0.1.0 - 2026-11-24

Initial release.

- `task init` creates a Laravel project from the latest installer, with a wizard or flags: the React, Vue and Livewire starter kits (with or without authentication), plain Blade, and React or Vue SPA stubs, with the add-ons Filament, Mailpit and Redis.
- Everything runs in Docker through Task: PHP 8.5, PostgreSQL 18 with a separate `testing` database, and Bun instead of Node. Hot reload works inside the container.
- `task check` runs Rector, Pint, Oxlint and Oxfmt, the TypeScript check, Larastan at level max, Pest with arch tests in parallel, and 100% type and code coverage. Code of the starter kit that does not pass is recorded once at `init`, so new code starts without exceptions.
- laravel-data with generated TypeScript types for the React, Vue and SPA stacks, and PAO for compact tool output for agents.
- `AGENTS.md`, Claude Code permissions and `task agent`, which runs Claude Code in a sandbox container without access to secrets, git or the Docker setup.
- A production image on FrankenPHP, non-root with a health check.
- CI for generated projects, weekly Dependabot updates with automatic merging of minor and patch updates, and a smoke test that builds every stack of the template.
- Architecture decision records in `docs/decisions/`.
