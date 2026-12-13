variable "name" {
  type = string
}

variable "domain_name" {
  type = string
}

variable "lambda_function_url" {
  type = string
}

variable "validation_record_fqdns" {
  type = list(string)
}

variable "tags" {
  type    = map(string)
  default = {}
}
