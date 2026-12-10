locals {
  # Which GitHub pushes start each environment and where deployment pauses.
  release = {
    dev  = { push_branch_filter = null, require_approval = false }
    stg  = { push_branch_filter = "release/sprint-*", require_approval = false }
    prod = { push_branch_filter = "release/sprint-*", require_approval = true }
  }[var.environment]

  name = "${var.environment}-${var.application}"

  # The branch also supplies the default revision for manual starts.
  github = {
    connection_arn     = var.github_connection_arn
    repository         = var.github_repository
    branch             = "main"
    push_branch_filter = local.release.push_branch_filter
  }

  # ECR stores the API image. S3 stores the files passed between pipeline actions.
  ecr_repository_name = local.name
  artifact_bucket     = var.artifact_bucket

  # These files live in the API repository. Each environment has its own task template.
  dockerfile_path      = "api/Dockerfile"
  task_definition_path = "deploy/${var.environment}/taskdef.json"

  # The build uses the container mapping. The deployment group uses the service and ALB.
  container = {
    name = var.target.container
    port = var.target.port
  }
  ecs_service = {
    cluster            = var.target.cluster
    name               = var.target.service
    listener_arn       = var.target.listener_arn
    blue_target_group  = var.target.blue_target_group
    green_target_group = var.target.green_target_group
  }
}

module "api_ecr" {
  source = "./modules/ecr"
  name   = local.ecr_repository_name
}

module "api_build" {
  source = "./modules/build"

  name                 = "${local.name}-build"
  role_arn             = var.roles.build
  repository_url       = module.api_ecr.repository_url
  dockerfile_path      = local.dockerfile_path
  task_definition_path = local.task_definition_path
  container            = local.container.name
  port                 = local.container.port
}

module "api_deploy" {
  source = "./modules/ecs-blue-green"

  name     = local.name
  role_arn = var.roles.deploy
  service  = local.ecs_service
}

module "api_pipeline" {
  source = "./modules/pipeline"

  name               = "${local.name}-pipeline"
  role_arn           = var.roles.pipeline
  artifact_bucket    = local.artifact_bucket
  github             = local.github
  require_approval   = local.release.require_approval
  build_project_name = module.api_build.project_name
  deploy             = module.api_deploy.target
}

output "pipeline_name" {
  description = "Name of the deployment pipeline."
  value       = module.api_pipeline.pipeline_name
}
