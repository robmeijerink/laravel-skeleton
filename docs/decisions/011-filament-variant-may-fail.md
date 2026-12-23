# 011: The Filament Variant of the Smoke Test May Fail Until It Installs Again

## Context
Advisory PKSA-fzw3-cjhk-3239 (high, 2026-12-23: unbounded attributes in a crafted ODS or XLSX file exhaust memory) affects `openspout/openspout` `>=3.4.0 <=5.16.0`. Every version of Filament requires `openspout ^4.23`, and there is no 4.x without the advisory, so `pun require filament/filament` cannot resolve while Pun and Composer block insecure versions (the default). Real Composer in a clean container gives the same result, so it is not caused by the template. `--livewire --filament` is one of the seven smoke-test jobs, and the release workflow needs a passing run.

## Decision
* **The `--livewire --filament` job has `continue-on-error`** in `.github/workflows/skeleton-smoke.yml`. It still runs on every push and weekly and shows red, but it does not fail the run, so a release can go out. The other six variants still must pass.
* **The advisory is not ignored.** Neither `audit.ignore` nor `--no-security-blocking` is used: a new project with Filament would get a version with a known denial of service, and a release should not do that by itself.
* **`--filament` fails for now.** `task init -- --filament` stops at `pun require filament/filament` with Pun's resolver message; the README says so next to the option.
* **Filament has to work again at the next release.** The line goes when `filament/filament` resolves, which happens when openspout publishes a 4.x without the advisory or Filament moves to openspout 5 (PHP 8.4 or later). To check: create a Livewire starter kit project in the dev image and run `pun require filament/filament`.
