# Production host inventory

What runs on the production host, where it lives, and how it is managed. It contains no secret values. The host is one Hetzner dedicated server running Debian 11 (kernel 5.10).

## What runs

Everything is a systemd service or a package service; nothing runs in Docker on the host.

The application services run from `/RaidHub`: atlas, hermes and zeus (Go binaries in `/RaidHub/bin`, built from the Services repo), the API (`/RaidHub/API-env/api`, with a second copy `api2` beside it) and the Discord bot (a Python app under `/RaidHub/raidhub-discord`). `cloudflared` carries all inbound traffic through the Cloudflare tunnel.

The datastores are Postgres 13.16, ClickHouse 24.7.4, Redis 6.0 and RabbitMQ 3.13, all from system packages. Postgres keeps extra tablespaces and ClickHouse keeps its data under `/RaidHub` on the large data mount. Prometheus runs from a hand-installed binary under its own unit and Promtail ships journald and cron logs; both push to Grafana Cloud. Loki and Grafana do not run on the host.

Scheduled work is root's crontab, installed from `cron/jobs.crontab`; its jobs call the tool binaries in `/RaidHub/bin`.

## What is managed from this repository

The Ansible playbook in `ansible/` (applied on every merge to main and checked nightly) manages: the `/RaidHub` mount, permissions of the environment files, RabbitMQ, the firewall, Postgres role logins, SSH access, certbot, the ClickHouse profile, the cron schedule, and the Prometheus and Promtail configs. Database schemas come from `datastores/` and are applied with goose: ClickHouse by the playbook, Postgres by the approval-gated `migrate` job, and a nightly `schema-check` run fails when production's schema differs from the migrations. Everything under `terraform/` describes the Cloudflare side.

## What is not managed here yet

- Installing the packages themselves (Postgres, ClickHouse, Redis, RabbitMQ, cloudflared) and the systemd units for the apps. A rebuild still needs these done by hand.
- Application deploys: the API and Discord bot have deploy scripts on the host (`/RaidHub/API-env/deploy.sh`, `/RaidHub/deployment/deploy-discord.sh`) and the Services binaries are built into `/RaidHub/bin`. None of this is driven from a pipeline.
- Files that exist only on the host and must be recreated from 1Password on a rebuild: the environment files listed in `ansible/roles/secret_files/defaults/main.yml`, and the Grafana Cloud password files next to the Prometheus and Promtail configs.
- Database contents. There is no tested restore until the backup work in #48 is done.

## Rebuild order

1. Install the OS and the packages above, then mount the data volume at `/RaidHub`.
2. Create the secret files from 1Password.
3. Apply the Ansible playbook.
4. Restore the databases from backup, or run `goose up` for an empty schema.
5. Deploy the applications with their scripts, then confirm the nightly host check reports no changes.
