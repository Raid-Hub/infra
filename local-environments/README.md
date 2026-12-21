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

The API and Services test suites run against the shared Postgres on port 5432 and delete rows from it. A run of those tests wipes any real data loaded there, which silently emptied the local environment in the middle of a visual comparison. `backend.sh` therefore starts a second Postgres as its own compose project (`raidhub-local`, container `raidhub-local-postgres-1`) on port 5433, migrates and seeds it, and points the API and the data tools at it. Truncating the shared database leaves it untouched. Connect with `docker exec raidhub-local-postgres-1 psql -U dev -d raidhub`.

## What it needs

Docker running, bun, Go, and the `op` 1Password CLI signed in to the personal account (`op signin --account my.1password.com`). The Bungie key is read from the personal vault `RaidHub`, items "Bungie Local API Key 1" and "Bungie Local API Key 2" (each holds an API key plus its OAuth client id and secret). Set `BUNGIE_API_KEY` to override it. The same item's `oauth client_id` and `oauth client_secret` fields are written to `Web-App/.env.local` as `BUNGIE_CLIENT_ID` and `BUNGIE_CLIENT_SECRET` (override with the same env names), which sign-in needs. Without a key the API still starts, but the Bungie manifest toast and status banner show errors and `data.sh` cannot run.

The keys belong to a Bungie developer app registered at https://www.bungie.net/en/Application; add a new key there if both are ever revoked.

## Known gaps

`/status` on the local API returns a RabbitMQ error, so the site shows its red status banner. The API reads a queue named `pgcr_blocked`, but Services declares `pgcr_blocked_retry` (renamed in November 2025), so the lookup 404s on any stack built from current Services (Raid-Hub/API#188). It is the same on every branch of the site, so it does not affect before and after comparisons.

`process-single-pgcr` panics at its last step if RabbitMQ is unreachable. The instance is already committed by then, so `data.sh` judges success by counting rows in Postgres.

Raid image lists are empty because the local S3 bucket is empty, so splash images are missing in screenshots.

An older, unrelated container named `services-rabbit-1` can hold port 5672 and stop RaidHub's own RabbitMQ from publishing its ports. Stop it, then recreate ours with `docker compose --env-file .env up -d --force-recreate rabbitmq` from the Services checkout.

## Comparing two builds of the site

`next start` each build on its own port, and open each in its own isolated browser context. The API reflects the request's `Origin` in `Access-Control-Allow-Origin` and caches the response for 30 seconds without `Vary: Origin` (Raid-Hub/API#169), so two sites sharing one browser cache fail CORS.
