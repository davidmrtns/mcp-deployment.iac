output "lambda_function_name" {
  value = module.lambda.function_name
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "lambda_function_url" {
  value = module.lambda.function_url
}

output "lambda_url_hostname" {
  value = module.lambda.function_url_hostname
}

output "mcp_endpoint" {
  value = "https://${var.domain_name}${local.server.path_prefix}"
}

output "cloudfront_domain_name" {
  value = module.lambda_https.cloudfront_domain_name
}
