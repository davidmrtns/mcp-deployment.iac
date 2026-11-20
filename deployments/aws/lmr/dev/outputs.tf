output "alb_dns_name" { value = module.load_balancer.alb_dns_name }
output "route53_zone_id" { value = module.dns.zone_id }
output "route53_name_servers" { value = module.dns.name_servers }
output "certificate_arn" { value = module.dns.certificate_arn }
output "ecs_cluster_name" { value = module.ecs_cluster.cluster_name }
output "mcp_services" { value = { for name, service in module.mcp_service : name => service.service_name } }
