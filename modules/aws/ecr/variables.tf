variable "repository_name" {
  type = string
}
variable "immutable_tags" {
  type    = bool
  default = true
}
variable "force_delete" {
  type    = bool
  default = false
}
variable "tags" {
  type    = map(string)
  default = {}
}
