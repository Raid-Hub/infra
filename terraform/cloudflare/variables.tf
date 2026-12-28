variable "account_id" {
  type        = string
  description = "Cloudflare account ID."
}

variable "zone_id" {
  type        = string
  description = "Zone ID for raidhub.io."
}

variable "egress_ip" {
  type        = string
  description = "Only source address allowed to call outbound-webhooks.raidhub.io. Not committed; set TF_VAR_egress_ip."
  sensitive   = true
}

variable "private_rules" {
  description = "Custom security rules that are not published. Set them in a gitignored *.auto.tfvars file."
  sensitive   = true
  type = list(object({
    ref               = string
    description       = string
    expression        = string
    action            = string
    enabled           = bool
    action_parameters = optional(object({ ruleset = optional(string) }))
    logging           = optional(object({ enabled = bool }))
  }))
}
