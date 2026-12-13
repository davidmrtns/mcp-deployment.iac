variable "name_prefix" {
  type = string
}
variable "server_name" {
  type = string
}
variable "image" {
  type = string
}
variable "cpu" {
  type = number
}
variable "memory" {
  type = number
}
variable "desired_count" {
  type = number
}
variable "container_port" {
  type    = number
  default = 8080
}
variable "health_check_path" {
  type    = string
  default = "/health"
}
variable "path_prefix" {
  type = string
}
variable "listener_priority" {
  type = number
}
variable "aws_region" {
  type = string
}
variable "vpc_id" {
  type = string
}
variable "private_subnet_ids" {
  type = list(string)
}
variable "cluster_arn" {
  type = string
}
variable "alb_security_group_id" {
  type = string
}
variable "https_listener_arn" {
  type    = string
  default = ""
}
variable "http_listener_arn" {
  type    = string
  default = ""
}
variable "enable_http_routes" {
  type    = bool
  default = false
}
variable "enable_https_routes" {
  type    = bool
  default = false
}
variable "environment" {
  type    = map(string)
  default = {}
}
variable "secret_environment" {
  type    = map(string)
  default = {}
}
variable "secret_kms_key_arns" {
  type    = list(string)
  default = []
}

variable "repository_credentials_secret_arn" {
  type        = string
  description = "ARN of a Secrets Manager secret containing GHCR Docker auth JSON"
  default     = ""
}
variable "log_retention_days" {
  type    = number
  default = 30
}
variable "enable_execute_command" {
  type    = bool
  default = false
}
variable "tags" {
  type    = map(string)
  default = {}
}
