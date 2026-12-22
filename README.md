# infra

Private infrastructure for RaidHub.

## Prometheus and Promtail on the host

The Ansible `observability` role owns `/etc/prometheus/prometheus.yml` and `/etc/promtail/promtail-config.yaml` on the production host. They differ from the dev configs under `observability/`, which are only for the local compose stack. Both push to Grafana Cloud with a password read from `grafana-cloud.password` next to each config (root-owned, readable by the service). Those two files live only on the host and are never in this repo; the role fails with a pointer if one is missing. After a rebuild, recreate them from the Grafana Cloud credentials in 1Password.
