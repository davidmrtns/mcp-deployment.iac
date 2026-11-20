variable "aws_region" {
  type    = string
  default = "sa-east-1"
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "company_name" {
  type    = string
  default = "lmr"
}
variable "vpc_cidr" {
  type    = string
  default = "10.21.0.0/16"
}
variable "zone_name" {
  type        = string
  description = "Apex Route 53 hosted zone name, for example empresa.com"
}

variable "domain_name" {
  type        = string
  description = "Fully qualified MCP endpoint, for example mcp.empresa.com"
}

variable "repository_credentials_secret_arn" {
  type        = string
  description = "Optional Secrets Manager ARN containing GHCR Docker auth JSON"
  default     = ""
}
variable "enable_nat_gateway" {
  type    = bool
  default = true
}
variable "enable_execute_command" {
  type    = bool
  default = false
}
