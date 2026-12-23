# Local environments

Scripts that give any developer or agent a real, working RaidHub environment on their machine: the real API, a Postgres seeded with the real definitions, and real raid data from Bungie. Nothing here is mocked, so a build or a screenshot taken against it is evidence about the real code.

Run them from anywhere; they find the sibling `API`, `Services` and `Web-App` checkouts next to this repo.

```
local-environments/backend.sh   # database stack, API on :8100, minted API key, Web-App/.env.local
local-environments/data.sh      # loads your most recent real raid instances from Bungie
```

`backend.sh` starts the shared stack in `dev-stack/up.sh` (Postgres, ClickHouse, RabbitMQ, Prometheus) and an isolated Postgres on 5433, runs the API from `origin/main` in its own worktree at `../API-local` so it does not depend on whatever branch someone has checked out in `../API`, starts a local S3 for the API's R2 splash-image listing, and mints a local API key into `API-local/api-keys.json`. If a `Web-App` checkout is next to this repo it also writes `Web-App/.env.local` with the key.

`data.sh` finds a player by Bungie name, takes their latest raid instances, and processes each with the Services `process-single-pgcr` tool through a local Zeus gateway. The Bungie name defaults to the field `local test bungie name` on the 1Password item below; set `RAIDHUB_LOCAL_BUNGIE_NAME` to use another, and `RAIDHUB_LOCAL_INSTANCES` to load more or fewer than three.

The API runs on port 8100 (not the shared default 8000), under a small supervisor that restarts it if something kills it, and `backend.sh` only ever stops the process it started itself.

## Why the database is separate

The API and Services test suites run against the shared Postgres on port 5432 and delete rows from it. A run of those tests wipes any real data loaded there, which silently emptied the local environment in the middle of a visual comparison. `backend.sh` therefore starts a second Postgres from `dev-stack/compose.yml` as its own compose project (`raidhub-local`, container `raidhub-local-postgres-1`) on port 5433, migrates it with goose, seeds it with the Services seed tool, and points the API and the data tools at it. Truncating the shared database leaves it untouched. Connect with `docker exec raidhub-local-postgres-1 psql -U dev -d raidhub`.

## What it needs

Docker running, goose, bun, Go, and the `op` 1Password CLI signed in to the personal account (`op signin --account my.1password.com`). The Bungie key is read from the personal vault `RaidHub`, items "Bungie Local API Key 1" and "Bungie Local API Key 2" (each holds an API key plus its OAuth client id and secret). Set `BUNGIE_API_KEY` to override it. The same item's `oauth client_id` and `oauth client_secret` fields are written to `Web-App/.env.local` as `BUNGIE_CLIENT_ID` and `BUNGIE_CLIENT_SECRET` (override with the same env names), which sign-in needs. Without a key the API still starts, but the Bungie manifest toast and status banner show errors and `data.sh` cannot run.

The keys belong to a Bungie developer app registered at https://www.bungie.net/en/Application; add a new key there if both are ever revoked.

## Known gaps

`backend.sh` declares the `pgcr_blocked` queue the API's `/status` route reads, because current Services no longer declares it (Raid-Hub/API#188). Without it `/status` returns a RabbitMQ 404 and the site shows its red status banner.

`process-single-pgcr` panics at its last step if RabbitMQ is unreachable. The instance is already committed by then, so `data.sh` judges success by counting rows in Postgres.

Raid image lists are empty because the local S3 bucket is empty, so splash images are missing in screenshots.

An older, unrelated container named `services-rabbit-1` can hold port 5672 and stop RaidHub's own RabbitMQ from publishing its ports. Stop it, then recreate ours with `docker compose -f dev-stack/compose.yml up -d --force-recreate rabbitmq` from this repo.

## Comparing two builds of the site

`next start` each build on its own port, and open each in its own isolated browser context. The API reflects the request's `Origin` in `Access-Control-Allow-Origin` and caches the response for 30 seconds without `Vary: Origin` (Raid-Hub/API#169), so two sites sharing one browser cache fail CORS.

## Signing in locally

Owner-only Web-App features (the account page, anything behind `user.*`) need a signed-in session. Real Bungie sign-in cannot be driven by an agent: Bungie sends you to a platform login (Steam, PSN, Xbox, Epic) that needs the owner's own credentials, and the Bungie OAuth app (client 42678) only registers the redirect `https://localhost:5173/oauth/callback`. If you can sign in by hand, run a small HTTPS forwarder on 5173 (cert from `mkcert localhost`) that answers `/oauth/callback` with a 302 to `<site>/api/auth/callback/bungie` plus the same query string, and set `NEXTAUTH_URL` to that site. The state cookie is host-scoped, not port-scoped, so the callback accepts it. Another agent may already hold 5173, so check `lsof -ti :5173 -sTCP:LISTEN` first and do not kill it.

Without a Bungie login, `seed-session.sh` writes a user, an account, the player's Destiny profiles and a session into the Web-App's local libSQL file, and prints the session token. This is a seeded row, not a login: it proves owner-only code paths, not the OAuth flow, so say so in the PR. The Bungie account row holds a placeholder token, so anything that needs the user's own Bungie token (private collections) is not exercised, while public Bungie reads work.

```
cd Web-App && bunx prisma migrate deploy      # creates prisma/raidhub-sqlite.db
infra/local-environments/seed-session.sh <bungie membership id> <destiny id>:<membership type>[:primary] ...
```

The Bungie membership id and the Destiny memberships come from `GET /Platform/Destiny2/254/Profile/<destiny id>/LinkedProfiles/?getAllMemberships=true`. Set `WEBAPP_DIR` when the site runs from a Web-App worktree rather than the sibling checkout. Then start the site (`NEXTAUTH_URL=http://localhost:<port> bunx next start -p <port>`), open any page of it, and set the cookie in the browser on that origin: `document.cookie = "authjs.session-token=<token>; path=/"`. Reload `/account`. Cookies are per host, so `127.0.0.1:<port>` is a signed-out view of the same site, which is how to check what other visitors see. A session seeded for a second user is how to check that a non-owner is refused.
