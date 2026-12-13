variable "aws_region" {
  type    = string
  default = "us-east-2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "company_name" {
  type    = string
  default = "lmr"
}

variable "domain_name" {
  type        = string
  description = "Fully qualified hostname for the Lambda MCP endpoint."
}

variable "cloudflare_zone_id" {
  type        = string
  description = "Cloudflare Zone ID containing domain_name."
}

variable "lambda_url_hostname" {
  type        = string
  description = "Hostname from the Lambda Function URL, added to the server's Host allowlist."
  default     = ""
}

variable "lambda_memory_size" {
  type        = number
  description = "Lambda memory in MB (also affects available CPU)."
  default     = 512
}

variable "lambda_timeout" {
  type        = number
  description = "Maximum Lambda invocation duration in seconds."
  default     = 60
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "mcp_auth_tokens" {
  type        = string
  description = "MCP_AUTH_TOKENS value passed to the function."
  sensitive   = true
}
