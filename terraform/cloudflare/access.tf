locals {
  github_actions_token_ids = [
    "f08d0c36-4a4c-4db8-b8a2-7f60d1c86ee1",
    "d826afbc-c928-43f8-8240-b6b1796418a3",
  ]
}

resource "cloudflare_zero_trust_access_policy" "github_actions" {
  account_id       = var.account_id
  name             = "GitHub Actions 2"
  decision         = "non_identity"
  session_duration = "30m"
  connection_rules = { rdp = {} }
  include          = [for id in local.github_actions_token_ids : { service_token = { token_id = id } }]
}

resource "cloudflare_zero_trust_access_policy" "allow_admins" {
  account_id = var.account_id
  name       = "Allow Admins"
  decision   = "allow"
  include = [
    { email_domain = { domain = "raidhub.io" } },
    { email = { email = var.access_admin_email } },
  ]
}

resource "cloudflare_zero_trust_access_application" "raidhub" {
  account_id                 = var.account_id
  name                       = "RaidHub"
  type                       = "self_hosted"
  domain                     = "ssh.raidhub.io"
  session_duration           = "168h"
  app_launcher_visible       = true
  http_only_cookie_attribute = true
  destinations               = [for h in ["ssh", "prometheus", "clickhouse", "rabbit", "zeus"] : { type = "public", uri = "${h}.raidhub.io" }]
  policies = [
    { id = cloudflare_zero_trust_access_policy.github_actions.id, precedence = 1 },
    { id = cloudflare_zero_trust_access_policy.allow_admins.id, precedence = 2 },
  ]
}
