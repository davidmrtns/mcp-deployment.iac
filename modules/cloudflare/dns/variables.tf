variable "zone_id" { type = string }
variable "validation_options" { type = any }
variable "application_name" { type = string }
variable "target" { type = string }
variable "target_type" {
  type    = string
  default = "CNAME"
}

variable "proxied" {
  type    = bool
  default = true
}
