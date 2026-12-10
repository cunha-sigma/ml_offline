variable "name" {
  type = string
}

variable "role_arn" {
  type = string
}

variable "artifact_bucket" {
  type = string
}

variable "github" {
  type = object({
    connection_arn     = string
    repository         = string
    branch             = string
    push_branch_filter = string
  })
}

variable "require_approval" {
  type = bool
}

variable "build_project_name" {
  type = string
}

variable "deploy" {
  type = object({
    application = string
    group       = string
  })
}
