output "application_hostname" {
  value = try(cloudflare_record.application[0].hostname, "")
}

output "validation_fqdns" {
  value = [for record in cloudflare_record.validation : record.hostname]
}
