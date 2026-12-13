terraform {
  required_providers {
    cloudflare = {
      source = "cloudflare/cloudflare"
    }
  }
}

locals {
  validation_records = {
    for option in var.validation_options : option.domain_name => {
      name  = trimsuffix(option.resource_record_name, ".")
      value = trimsuffix(option.resource_record_value, ".")
      type  = option.resource_record_type
    }
  }
}

resource "cloudflare_record" "validation" {
  for_each = local.validation_records

  zone_id = var.zone_id
  name    = each.value.name
  value   = each.value.value
  type    = each.value.type
  ttl     = 1
  proxied = false
}

resource "cloudflare_record" "application" {
  count   = var.application_name != "" ? 1 : 0
  zone_id = var.zone_id
  name    = var.application_name
  value   = var.target
  type    = var.target_type
  ttl     = 1
  proxied = var.proxied
}

