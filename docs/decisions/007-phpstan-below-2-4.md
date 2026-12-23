# 007: PHPStan Stays Below 2.4 Until Pest's Type Coverage Supports It

**Status: ended 2026-12-22.** `pest-plugin-type-coverage` 5.1.2 (2026-12-06, "Support PHPStan 2.4 in type coverage") calls `transform()` with the number of arguments the installed PHPStan takes, so `init` no longer constrains PHPStan.

## Context
Everything in the template floats to the latest release ([004](004-stack-choices.md)). PHPStan 2.4.0 (2026-12-04, the morning it was released) added a fifth parameter to `RuleErrorTransformer::transform()`. `pestphp/pest-plugin-type-coverage` 5.1.1 still calls it with four, so every `pest --type-coverage` run ends in an `ArgumentCountError`. The plugin allows `^2.3.5`, so Composer installs 2.4.0 anyway. `init` measures type coverage, so `task init` failed for every stack, and with it the smoke test.

## Decision
* **`init` requires `phpstan/phpstan:<2.4`** next to the Pest plugins, so a new project gets 2.3.7, the newest version the plugin works with.
* **Temporary, with a known end.** The constraint goes when `pest-plugin-type-coverage` releases support for PHPStan 2.4. To check: run `task init` without the constraint (the line is marked in `.skeleton/install.sh`) or read the plugin's releases.
* **Why not wait for the fix without a constraint:** the template, its CI and every new project stay broken for the whole time, while one constraint keeps them working and costs one line to remove.
* **Why not drop type coverage:** it is one of the rules of the project ([AGENTS.md](../../AGENTS.md)); 100% type coverage is checked by `test:types`.
