variable "function_name" {
  type = string
}

variable "image_uri" {
  type = string
}

variable "ecr_repository_name" {
  type = string
}

variable "region" {
  type = string
}

variable "memory_size" {
  type = number
}

variable "timeout" {
  type = number
}

variable "log_retention_days" {
  type = number
}

variable "environment_variables" {
  type      = map(string)
  sensitive = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
