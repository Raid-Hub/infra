variable "account_id" {
  type        = string
  description = "Cloudflare account ID."
}

variable "zone_id" {
  type        = string
  description = "Zone ID for raidhub.io."
}

variable "access_admin_email" {
  type        = string
  description = "Individual email allowed through the Allow Admins Access policy."
}
