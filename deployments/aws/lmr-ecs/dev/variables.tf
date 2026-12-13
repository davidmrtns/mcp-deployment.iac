variable "aws_region" {
  type    = string
  default = "sa-east-1"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "company_name" {
  type    = string
  default = "lmr"
}
variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
variable "zone_name" {
  type        = string
  description = "Optional apex Route 53 hosted zone name"
  default     = ""
}

variable "cloudflare_zone_id" {
  type        = string
  description = "Cloudflare Zone ID for davidmrtns.dev"
  default     = ""
}

variable "domain_name" {
  type        = string
  description = "Optional fully qualified MCP endpoint"
  default     = ""
}

variable "manage_application_dns" {
  type        = bool
  description = "Whether this ECS deployment manages the application DNS record."
  default     = false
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
