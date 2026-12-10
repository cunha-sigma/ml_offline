variable "name" {
  type = string
}

variable "role_arn" {
  type = string
}

variable "service" {
  type = object({
    cluster            = string
    name               = string
    listener_arn       = string
    blue_target_group  = string
    green_target_group = string
  })
}
