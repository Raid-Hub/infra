resource "cloudflare_workers_custom_domain" "auth_raidhub_io" {
  account_id = var.account_id
  zone_id    = var.zone_id
  hostname   = "auth.raidhub.io"
  service    = "raidhub-auth"
}
