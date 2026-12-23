# 010: phpredis Stays on 6.3 Until the Extension Installer Builds 6.4

## Context
Everything in the template floats to the latest release ([004](004-stack-choices.md)). phpredis 6.4.0 (2026-12-22) asks during the build whether to enable its `phpser` serializer. `install-php-extensions` 2.13.4 (2026-11-24, the newest release, and the copy in the FrankenPHP image) answers yes, and the build stops with `Cannot find php_phpser_api.h` ([mlocati/docker-php-extension-installer#1414](https://github.com/mlocati/docker-php-extension-installer/issues/1414), closed 2026-12-23 without a release). A build that does not start from a cached layer fails: the development image, the production image, and so the smoke test on a clean runner.

## Decision
* **The `redis` extension is installed as `redis-^6.3`** in `Dockerfile` and `.devcontainer/Dockerfile`, which gives phpredis 6.3.0. The installer takes this notation, and the issue names it as the way around.
* **Temporary, with a known end.** The constraint goes when an `install-php-extensions` release after 2.13.4 builds phpredis 6.4. To check: build the dev image without the constraint (`docker compose -f .devcontainer/docker-compose.yml build --no-cache app`) or read the installer's releases.
* **Why not wait without a constraint:** the template and every new project cannot build a fresh image for the whole time, while one constraint keeps them building and costs one word to remove.
