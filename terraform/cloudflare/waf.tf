# Zone custom security rules. Applying replaces the whole list, so a rule added only in the dashboard is removed.
# Rules that must not be published come from var.private_rules and run before the profile challenge.
resource "cloudflare_ruleset" "custom_firewall" {
  zone_id = var.zone_id
  name    = "default"
  kind    = "zone"
  phase   = "http_request_firewall_custom"

  rules = concat([
    {
      ref         = "76bbec3913164d1e908a80b04dcb6baa"
      description = "Singapore challenge"
      expression  = "(ip.src.country eq \"SG\" and http.host eq \"raidhub.io\")"
      action      = "js_challenge"
      enabled     = true
    },
    {
      ref         = "e888fb4e717343b9b0a96347ac12f01f"
      description = "Egress rules"
      expression  = "(ip.src ne ${var.egress_ip} and http.host eq \"outbound-webhooks.raidhub.io\")"
      action      = "block"
      enabled     = true
    },
    ], var.private_rules, [
    {
      ref         = "a809d58873594bbf93ec679c3ae21cc0"
      description = "/profile route challenge"
      # Only Google and Bing skip the challenge: letting in every verified bot brought heavy AhrefsBot crawling.
      expression = "(http.request.uri.path wildcard r\"/profile/*\" and http.host eq \"raidhub.io\" and not (cf.client.bot and (http.user_agent contains \"Googlebot\" or http.user_agent contains \"bingbot\")))"
      action     = "managed_challenge"
      enabled    = true
    },
  ])
}
