resource "cloudflare_zero_trust_tunnel_cloudflared_config" "hetzner" {
  account_id = var.account_id
  tunnel_id  = "c402f03f-8d71-4b7e-953b-09d852ca9780"

  config = {
    warp_routing = { enabled = false }
    ingress = [
      { hostname = "api.raidhub.io", service = "http://localhost:8000", origin_request = {} },
      { hostname = "api2.raidhub.io", service = "http://localhost:8001", origin_request = {} },
      { hostname = "ssh.raidhub.io", service = "ssh://localhost:22", origin_request = {} },
      { hostname = "rabbit.raidhub.io", service = "http://localhost:15672", origin_request = {} },
      { hostname = "clickhouse.raidhub.io", service = "http://localhost:8123", origin_request = { access = { required = false, team_name = "raidhub", aud_tag = [] } } },
      { hostname = "prometheus.raidhub.io", service = "http://localhost:9090", origin_request = {} },
      { hostname = "discord-integration.raidhub.io", path = "^/interactions", service = "http://localhost:8787", origin_request = {} },
      { hostname = "mcp.raidhub.io", service = "http://localhost:8788", origin_request = {} },
      { service = "http://localhost:80" },
    ]
  }
}
