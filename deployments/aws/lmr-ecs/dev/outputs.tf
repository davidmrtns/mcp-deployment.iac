output "alb_dns_name" { value = module.load_balancer.alb_dns_name }
output "certificate_arn" { value = var.zone_name != "" && var.domain_name != "" ? module.dns[0].certificate_arn : "" }
output "cloudflare_application_hostname" { value = var.manage_application_dns && var.zone_name != "" && var.domain_name != "" ? module.cloudflare_application[0].application_hostname : "" }
output "test_endpoint" { value = "http://${module.load_balancer.alb_dns_name}" }
output "cloudfront_domain_name" { value = module.cloudfront.domain_name }
output "cloudfront_https_url" { value = module.cloudfront.https_url }
output "ecs_cluster_name" { value = module.ecs_cluster.cluster_name }
output "mcp_services" { value = { for name, service in module.mcp_service : name => service.service_name } }
