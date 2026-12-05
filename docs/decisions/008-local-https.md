# 008: Development Serves HTTPS, Production Stays Plain HTTP Behind a Proxy

## Context
`task dev` served plain HTTP on port 8000. Several things only behave as in production over HTTPS: `Secure` and `SameSite=None` cookies, redirects from OAuth and payment providers that only accept `https://`, service workers, and HTTP/2 and HTTP/3. Production runs in a cloud or on Kubernetes, where the ingress or load balancer ends TLS; the production image serves plain HTTP on port 8080 as a non-root user ([README](../../README.md)).

## Decision
* **Caddy serves HTTPS in development.** `SERVER_NAME=localhost` (in `docker-compose.yml`) makes the image's Caddyfile obtain a certificate for `localhost` from Caddy's own local CA, and turns on HTTP/2 and HTTP/3. Nothing in the Caddyfile changes, so development still runs the production Caddyfile ([006](006-dev-on-frankenphp.md)). `init` sets `APP_URL=https://localhost`, and Laravel sees the request as secure because Caddy sets `HTTPS`.
* **Port 443.** TCP 443 is HTTPS (HTTP/1.1 and HTTP/2) and UDP 443 is HTTP/3, both bound to `127.0.0.1`. HTTP/3 advertises `h3=":443"`, so it only works when the browser reaches the container on 443; a port other than 443 would silently leave HTTP/3 unused. Like 8000 and 5173 before it, the port is fixed, so one project runs `task dev` at a time.
* **One CA for all projects.** Caddy keeps its local CA in `/data`, which is the shared Docker volume `php_caddy` (like `php_composer` and `bun_cache`). The CA root is valid for ten years, so `task trust` is run once per machine and covers every project built from the template. A volume per project would create a new CA, and a new trust step, for each one.
* **`task trust`** exports Caddy's root certificate from the volume (starting the server for a moment when it does not exist yet) and, on macOS, adds it to the system keychain with `security add-trusted-cert`, which asks for your password. On other systems it prints the path of the certificate to trust in the system or the browser.
* **Vite stays on `http://localhost:5173`.** Browsers treat `localhost` as a secure origin, so the page on `https://localhost` loads the Vite client and its HMR WebSocket without mixed-content blocking.
* **Production is unchanged:** plain HTTP on 8080 behind the ingress or load balancer, which ends TLS and offers HTTP/2 and HTTP/3 at the edge.
