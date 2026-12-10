variable "environment" {
  description = "Environment this Terraform root configures."
  type        = string

  validation {
    condition     = contains(["dev", "stg", "prod"], var.environment)
    error_message = "Use dev, stg, or prod."
  }
}

variable "application" {
  description = "Lowercase API application name."
  type        = string
  default     = "example-api"
}

variable "region" {
  description = "AWS Region for the connection and deployment resources."
  type        = string
}

variable "artifact_bucket" {
  description = "Name of the existing S3 pipeline artifact bucket."
  type        = string
}

variable "github_connection_arn" {
  description = "ARN of the active AWS CodeConnections connection to GitHub."
  type        = string
}

variable "github_repository" {
  description = "GitHub repository in owner/name format."
  type        = string
}

variable "roles" {
  description = "ARNs of existing service roles for CodePipeline, CodeBuild, and CodeDeploy."

  type = object({
    pipeline = string
    build    = string
    deploy   = string
  })
}

variable "target" {
  description = "Existing ECS service, load balancer, and API container mapping."

  type = object({
    cluster            = string
    service            = string
    listener_arn       = string
    blue_target_group  = string
    green_target_group = string
    container          = string
    port               = number
  })
}
