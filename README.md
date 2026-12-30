# infra

Private infrastructure for RaidHub, defined as code. Work is tracked as issues on the org board; this repo holds how things are built.

- `terraform/cloudflare`: DNS records, tunnel routes and custom security rules for raidhub.io. CI only formats and validates it; nothing applies it automatically.
- `ansible`: host configuration, applied by the `host` workflow on pushes to main.

Secrets are never stored here. They live in 1Password and are injected at run time.

## Prometheus and Promtail on the host

The Ansible `observability` role owns `/etc/prometheus/prometheus.yml` and `/etc/promtail/promtail-config.yaml` on the production host. They differ from the dev configs under `observability/`, which are only for the local compose stack. Both push to Grafana Cloud with a password read from `grafana-cloud.password` next to each config (root-owned, readable by the service). Those two files live only on the host and are never in this repo; the role fails with a pointer if one is missing. After a rebuild, recreate them from the Grafana Cloud credentials in 1Password.
