locals {
  dns_records = {
    discord_raidhub_io_txt               = { name = "_discord.raidhub.io", type = "TXT", content = "\"dh=67f7999d2866e93c009bf592be11b07d6056c5e7\"", ttl = 1, proxied = false, priority = null, comment = null }
    discord_raidhub_io_txt_1             = { name = "_discord.raidhub.io", type = "TXT", content = "\"dh=899c1972e2b0aa9e16634d155511e0ee1c640518\"", ttl = 1, proxied = false, priority = null, comment = null }
    discord_raidhub_io_txt_2             = { name = "_discord.raidhub.io", type = "TXT", content = "\"dh=a39d18dfbbbdfbc7be0831a2ff05e44f47d79d18\"", ttl = 1, proxied = false, priority = null, comment = null }
    discord_raidhub_io_txt_3             = { name = "_discord.raidhub.io", type = "TXT", content = "\"dh=a630856fd6804cbc0058b811c2f2d7ed6ce7d334\"", ttl = 1, proxied = false, priority = null, comment = null }
    discord_raidhub_io_txt_4             = { name = "_discord.raidhub.io", type = "TXT", content = "\"dh=e9175f93b7f7579fbe181f53479aa938f315ba8b\"", ttl = 1, proxied = false, priority = null, comment = null }
    discord_raidhub_io_txt_5             = { name = "_discord.raidhub.io", type = "TXT", content = "dh=fa42b384c29386129139277adeb697c2f7237b45", ttl = 1, proxied = false, priority = null, comment = null }
    domainconnect_raidhub_io_cname       = { name = "_domainconnect.raidhub.io", type = "CNAME", content = "connect.domains.google.com", ttl = 1, proxied = true, priority = null, comment = null }
    alpha_raidhub_io_a                   = { name = "alpha.raidhub.io", type = "A", content = "76.76.21.21", ttl = 1, proxied = false, priority = null, comment = null }
    api_docs_raidhub_io_cname            = { name = "api-docs.raidhub.io", type = "CNAME", content = "cname.vercel-dns.com", ttl = 1, proxied = true, priority = null, comment = null }
    api_raidhub_io_cname                 = { name = "api.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    api2_raidhub_io_cname                = { name = "api2.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    cdn_raidhub_io_cname                 = { name = "cdn.raidhub.io", type = "CNAME", content = "public.r2.dev", ttl = 1, proxied = true, priority = null, comment = null }
    clickhouse_raidhub_io_cname          = { name = "clickhouse.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    discord_integration_raidhub_io_cname = { name = "discord-integration.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    discord_raidhub_io_a                 = { name = "discord.raidhub.io", type = "A", content = "192.0.2.1", ttl = 1, proxied = true, priority = null, comment = "Created during Cloudflare Rules deployment process for discord" }
    google_domainkey_raidhub_io_txt      = { name = "google._domainkey.raidhub.io", type = "TXT", content = "\"v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAhv04sEfFUjOAa11Cc4clpyInLKPQhdCffO6PvVbzzzpUDi02BCghSbx7tXp0X1ge7NWpobxkRnkUGW4afup7NQYBa7XYuJesWfyTg8j9I6en+OOCXoxFm8l6cq0Mp5Qh0yXwBSZiESkiWyh7QdNk6Dq/miYqA1wk+RZgwthtvHadRvhN12+OLFurnFGFEJQqL\" \"o5klaJX8yCz/liVrCJCyIbtLfKnjYha9DOUWLr5fVRuwpU+ZVVungpLZf18Uplm0MrekWm0SvG7xla9HdR3HoKcm+q6Y1zrn7AxZqsRFHcOhh8nj5qPpnK4iQcSt8FCusSZpJmTyH8IDe/BlPW1UQIDAQAB\"", ttl = 1, proxied = false, priority = null, comment = null }
    mcp_raidhub_io_cname                 = { name = "mcp.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    outbound_webhooks_raidhub_io_aaaa    = { name = "outbound-webhooks.raidhub.io", type = "AAAA", content = "100::", ttl = 1, proxied = true, priority = null, comment = null }
    owen_raidhub_io_cname                = { name = "owen.raidhub.io", type = "CNAME", content = "cname.vercel-dns.com", ttl = 1, proxied = true, priority = null, comment = null }
    prometheus_raidhub_io_cname          = { name = "prometheus.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    rabbit_raidhub_io_cname              = { name = "rabbit.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    raidhub_io_cname                     = { name = "raidhub.io", type = "CNAME", content = "cname.vercel-dns.com", ttl = 1, proxied = true, priority = null, comment = null }
    raidhub_io_mx                        = { name = "raidhub.io", type = "MX", content = "alt1.aspmx.l.google.com", ttl = 1, proxied = false, priority = 5, comment = null }
    raidhub_io_mx_1                      = { name = "raidhub.io", type = "MX", content = "alt2.aspmx.l.google.com", ttl = 1, proxied = false, priority = 5, comment = null }
    raidhub_io_mx_2                      = { name = "raidhub.io", type = "MX", content = "alt3.aspmx.l.google.com", ttl = 1, proxied = false, priority = 10, comment = null }
    raidhub_io_mx_3                      = { name = "raidhub.io", type = "MX", content = "alt4.aspmx.l.google.com", ttl = 1, proxied = false, priority = 10, comment = null }
    raidhub_io_mx_4                      = { name = "raidhub.io", type = "MX", content = "aspmx.l.google.com", ttl = 1, proxied = false, priority = 1, comment = null }
    raidhub_io_txt                       = { name = "raidhub.io", type = "TXT", content = "\"v=spf1 include:_spf.google.com ~all\"", ttl = 1, proxied = false, priority = null, comment = null }
    ssh_raidhub_io_cname                 = { name = "ssh.raidhub.io", type = "CNAME", content = "c402f03f-8d71-4b7e-953b-09d852ca9780.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    staging_raidhub_io_cname             = { name = "staging.raidhub.io", type = "CNAME", content = "cname.vercel-dns.com", ttl = 1, proxied = true, priority = null, comment = null }
    torrent_raidhub_io_cname             = { name = "torrent.raidhub.io", type = "CNAME", content = "43be6158-9e89-45a5-b4d6-9566dd3172bf.cfargotunnel.com", ttl = 1, proxied = true, priority = null, comment = null }
    www_raidhub_io_cname                 = { name = "www.raidhub.io", type = "CNAME", content = "cname.vercel-dns.com", ttl = 1, proxied = false, priority = null, comment = null }
  }
}
resource "cloudflare_dns_record" "dns" {
  for_each = local.dns_records

  zone_id  = var.zone_id
  name     = each.value.name
  type     = each.value.type
  content  = each.value.content
  ttl      = each.value.ttl
  proxied  = each.value.proxied
  priority = each.value.priority
  comment  = each.value.comment
}
