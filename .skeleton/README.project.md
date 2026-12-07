# __NAME__

A Laravel application on PostgreSQL, created from [laravel-skeleton](https://github.com/robmeijerink/laravel-skeleton). Everything runs in Docker through [Task](https://taskfile.dev), so you only need Docker and Task on your machine.

## Getting started

```bash
task artisan -- migrate
task dev
```

`migrate` creates the database tables (without them the queue worker and the pages fail). `task dev` starts Laravel, a queue worker, the log viewer and Vite with hot reloading; open https://localhost (run `task trust` once first, see [HTTPS in development](#development-environment)). The first run takes a moment while Docker builds the image.

Run `task` on its own for a searchable menu of all commands (needs [fzf](https://github.com/junegunn/fzf)).

## Commands

Arguments for the underlying tool go after `--`.

| Command | What it does |
| :--- | :--- |
| `task dev` | Start the app at https://localhost |
| `task trust` | Trust the HTTPS certificate of `task dev`, once for all projects |
| `task down` | Stop the containers |
| `task check` | Run Pun (format, lint, analysis), the frontend checks, the tests and the type-coverage check. Run this before every commit. |
| `task test` | Run the tests, for example `task test -- --filter=UserTest` |
| `task fmt` | Format the code with Pun |
| `task artisan -- <command>` | Run Artisan, for example `task artisan -- make:model Post -m` |
| `task pun -- <command>` | Run Pun, for example `task pun -- require spatie/laravel-data` to add a package, or `task pun -- composer run qa` to run a Composer script |
| `task bun -- <command>` | Run Bun, for example `task bun -- add -d vitest` |
| `task shell` | Open a shell in the app container |
| `task agent` | Start Claude Code in the sandbox; Claude's own flags go after `--` |
| `task agent:update` | Rebuild the sandbox with the latest Claude Code |
| `task build` | Build the production image |
| `task build:dev` | Rebuild the development image with the latest Composer, Pun and Bun |

## Development environment

| Service | Address | |
| :--- | :--- | :--- |
| Laravel | https://localhost | The app with HTTPS, HTTP/2 and HTTP/3, a queue worker, the log viewer and Vite, together |
| Vite | http://localhost:5173 | Hot reloading for the frontend |
| PostgreSQL | `postgres:5432`, from the containers only | Database `app`, user `app`, password `secret`. Open a database shell with `task artisan -- db`. |

Mailpit (http://localhost:8025) and Redis (`localhost:6379`) are there too if you chose them during setup. All ports are only reachable from your own machine; change them in `.devcontainer/docker-compose.yml`. PostgreSQL is not published, so it never clashes with another project's database; add a `ports:` entry to the `postgres` service to connect a database tool.

**HTTPS.** Caddy makes the certificate for `localhost` itself, from its own local CA, and serves HTTP/2 and HTTP/3 too. Run `task trust` once to trust that CA (on macOS it adds it to the system keychain; Firefox keeps its own list and needs `security.enterprise_roots.enabled` in `about:config`). The CA lives in the Docker volume `php_caddy`, shared by every project made from this template, so you do this once per machine. Port 443 is bound on `127.0.0.1`, so one project runs `task dev` at a time.

**Hot reload.** Vite checks for changed files every 300 ms instead of waiting for file events, which do not always reach the container. Change the interval with `CHOKIDAR_INTERVAL` in `.devcontainer/docker-compose.yml`.

**VS Code.** Choose *Reopen in Container* to work inside the app container, with the Intelephense and Tailwind CSS extensions installed.

**Linux.** The app container runs as root, so files it creates (for example with `task artisan -- make:model`) are owned by root.

## Code quality

`task check` runs these in order and stops at the first failure:

1. **[Pun](https://punphp.com)** (`pun check --fix`, configured in `pun.toml`) formats the code with Pint's Laravel rules, applies Rector's dead-code, code-quality, type-declaration and PHP-upgrade sets, and analyses the code at PHPStan's level max, the strictest level, with Larastan's checks. If the starter kit's code did not pass the analysis, it is listed in `pun-baseline.toml`; keep that list from growing.
2. **Frontend checks**: Oxlint and Oxfmt (`bun run check:fix`) and, with TypeScript, the typecheck (`bun run types:check`).
3. **Pest** runs the tests in parallel, including the architecture rules in `tests/Unit/ArchTest.php`, and measures code coverage. The minimum is 100% (`test:coverage` in `composer.json`).
4. **Pest type coverage** checks that every parameter, return value and property has a type. The minimum is 100% (`test:types` in `composer.json`).

When an AI agent runs these tools, Pun and [PAO](https://github.com/laravel/pao) (for Pest and Artisan) make the output compact; for you it stays unchanged.

Pun and the frontend formatter change files; the other steps only report. CI runs the same steps but changes nothing, so it fails if any of them would still change something. `.prettierignore` keeps the frontend formatter away from the files that came with the template.

The steps are Composer scripts, which Pun runs, so `task check`, the AI sandbox and CI share one definition: `qa` runs them all, `qa:ci` is the CI version, and `pun`, `test:unit` and `test:types` run one step each (`task pun -- composer run test:unit`).

**Code coverage.** Every line of your code needs a test. Lines of the starter kit that its own tests did not reach are excluded with PHPUnit's markers: `// @codeCoverageIgnore` for a single line, or a `// @codeCoverageIgnoreStart` / `// @codeCoverageIgnoreEnd` pair around several. Remove a marker when you add a test for that code. Run `task test -- --coverage` for a report per file.

If the starter kit contained code that could not be typed automatically, that line is marked with `// @pest-ignore-type`. New code gets no such exceptions, for types or coverage.

[Essentials](https://github.com/nunomaduro/essentials) is also installed and changes some Laravel defaults:

- Models are strict (`Model::shouldBeStrict()`): reading an attribute that was not loaded, or filling one that is not fillable, throws an exception instead of failing silently. Relationships are eager loaded automatically, which prevents N+1 queries.
- Dates are immutable (`CarbonImmutable`).
- Tests cannot make real HTTP requests, and `sleep()` is faked.
- In production, generated URLs use HTTPS and destructive Artisan commands (such as `migrate:fresh`) are blocked.

To change any of these, publish the config with `task artisan -- vendor:publish --tag=essentials-config` and edit `config/essentials.php`.

## Typed data and generated TypeScript types

Projects with a TypeScript frontend (React, Vue and the SPAs) include [laravel-data](https://spatie.be/docs/laravel-data) and [TypeScript Transformer](https://github.com/spatie/laravel-typescript-transformer). Mark a data object or enum in `app/` with `#[TypeScript]`:

```php
#[TypeScript]
final class UserData extends Data
{
    public function __construct(public int $id, public string $name) {}
}
```

`task check` (or `task pun -- composer run types:generate`) then writes its type to `resources/js/generated/generated.d.ts`, where it is available as `App.Data.UserData`. Commit the file: CI regenerates it and fails if it is out of date, so the frontend can never use a type that no longer matches the backend.

## Configuration and secrets

`.env` is a link to `.secrets/.env`. Keep anything secret in `.secrets/`: the AI sandbox cannot read that folder, git ignores it, and it is left out of the production image.

Tests use the committed `.env.testing`, which contains only fake values, and run against a separate `testing` database. Running the tests never touches your development data.

Never run `php artisan config:cache` locally: it writes all your secrets in plain text to `bootstrap/cache/config.php`. If you did, undo it with `task artisan -- config:clear`.

## Working with AI agents

`AGENTS.md` tells agents (Claude Code, Codex, Cursor) how to work in this project; `CLAUDE.md` points to it. `.claude/settings.json` allows `task` and read-only git commands, asks before adding dependencies, and blocks direct `php`, `pun`, `composer`, `bun`, `node` and `npm` calls.

`task agent` starts Claude Code in its own container. The first time, Claude asks whether you trust the folder and you log in with `/login`; both are kept between sessions. The sandbox:

- sees only this project, not your home folder or the Docker socket;
- cannot read `.secrets/`;
- cannot change git, the Taskfile, the Docker setup or the Claude Code settings, and cannot commit or push;
- has its own copies of `vendor/` and `node_modules/`;
- runs as a non-root user with all Linux capabilities removed;
- uses only the `testing` database, through `.env.testing`.

Inside the sandbox, `task check`, `task test`, `task fmt`, `task artisan`, `task pun` and `task bun` work as on your machine.

The code an agent writes still runs on your machine when you run `task check` or `task dev`, and the sandbox has open network access. Review its changes before you run them. The [sandbox decision record](docs/decisions/002-agent-sandbox.md) explains the limits.

**Personal skills and instructions.** The sandbox mounts the Docker volumes `ai-skills-provider` (as Claude's skills folder) and `ai-instructions-provider` (at `/opt/ai-instructions`), read-only. Link them to a folder on your machine to use them:

```bash
docker volume rm ai-skills-provider
docker volume create --driver local --opt type=none --opt o=bind --opt device=$HOME/ai/skills ai-skills-provider
```

**Your own tasks.** Put machine-specific tasks in `Taskfile.local.yml`. Git ignores it.

## Production

`task build` creates an image based on [FrankenPHP](https://frankenphp.dev) that serves the app on port 8080. It runs as a non-root user and has a health check on `/up`.

- **Configuration.** Pass settings as environment variables when you start the container; nothing secret is stored in the image. You need at least `APP_KEY` (generate one with `task artisan -- key:generate --show`), `APP_ENV=production`, `APP_URL` and the `DB_` variables.
- **Deploying.** On every release, run `php artisan migrate --force` and `php artisan optimize` in the container.
- **HTTPS.** Put a reverse proxy or load balancer in front of the container. The image serves plain HTTP, because it runs as a non-root user and cannot open ports 80 and 443. It trusts the `X-Forwarded-*` headers of that proxy (`TRUSTED_PROXIES=*`, read by `config/trustedproxy.php`), so Laravel sees `https` and the client's address; set `TRUSTED_PROXIES` to the addresses of your ingress, comma separated, to trust only those.
- **Logs.** The image logs to stderr (`LOG_CHANNEL=stderr`), so `docker logs` and `kubectl logs` show them. Set `LOG_CHANNEL` to use another channel.
- **Caching.** Files in `/build/` are served with a one-year `Cache-Control`, because their names contain a hash, and OPcache does not check the files again (they never change in the image).
- **Background work.** The image runs only the web server. For queues and scheduled tasks, start the same image with `php artisan queue:work` or `php artisan schedule:work` as the command.
- **Kubernetes.** The image fits a Deployment as it is:
  - Use `/up` on port 8080 for the readiness and liveness probes; Kubernetes ignores the image's `HEALTHCHECK`.
  - Run queue workers and the scheduler from the same image with the commands above, or run `php artisan schedule:run` from a CronJob.
  - FrankenPHP starts twice as many PHP threads as it finds CPUs (the log line `FrankenPHP started` shows `total_threads`). Set `FRANKENPHP_CONFIG=num_threads N` to match the CPU limit of the container, and keep N times `memory_limit` (128M in `php.ini-production`) within its memory limit.
  - With a read-only root filesystem, mount writable volumes (for instance `emptyDir`) on `/data/caddy`, `/config/caddy`, `bootstrap/cache`, `storage/logs`, `storage/framework/cache`, `storage/framework/sessions` and `storage/framework/views`. A volume on `storage` itself would hide the directories the image creates.
  - With several replicas, keep sessions and cache in Redis or the database and uploads in object storage. Logs already go to stderr.
- **Worker mode.** The image runs classic mode: every request boots the app. Laravel Octane keeps it in memory, which is faster and needs a decision per project, for development and production together: see [stack choices](docs/decisions/004-stack-choices.md).
- **Files.** Mount a volume at `/app/storage/app` (writable for `www-data`), or store uploads in object storage. The image links `public/storage` to `storage/app/public`, so files of the `public` disk are served from there.
- **Server-side rendering.** Inertia SSR is not included, because the image contains no JavaScript runtime. The app works without it.

## Keeping it up to date

Dependabot checks every week for updates to the Composer packages (including Pun itself), the Bun packages, the Docker images and the GitHub Actions. It does not read the PHP version from the FrankenPHP tag, so you change that by hand in both Dockerfiles; CI fails with a message when they differ. Minor and patch updates merge themselves once CI passes; major updates and failing updates wait for you.

For this to work, set up the repository once:

1. Go to **Settings → General** and enable **Allow auto-merge**.
2. Go to **Settings → Rules → Rulesets**, create a branch ruleset for the default branch, enable **Require status checks to pass**, and add **Format, Analyse & Test** and **Build Docker Image**. The checks appear in the list after CI has run once.
3. In the same ruleset, enable **Block force pushes** and **Restrict deletions**, and add **Repository admin** to the bypass list.

Without a ruleset, nothing is merged automatically.

## Design decisions

The reasoning behind the setup is in [`docs/decisions/`](docs/decisions/). Add a new record there for each architectural decision you make.
