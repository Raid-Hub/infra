# infra

Infrastructure for RaidHub, defined as code and applied by CI. Work is tracked as issues on the org board; this repo holds how things are built.

- `terraform/cloudflare`: DNS records and tunnel routes for raidhub.io.
- Host configuration (Ansible) and the CI workflows are added by their own pull requests.

Secrets are never stored here. They live in 1Password and are injected at run time.
