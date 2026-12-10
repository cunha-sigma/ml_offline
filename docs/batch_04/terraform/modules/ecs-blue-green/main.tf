resource "aws_codedeploy_app" "api" {
  name             = var.name
  compute_platform = "ECS"
}

resource "aws_codedeploy_deployment_group" "api" {
  app_name               = aws_codedeploy_app.api.name
  deployment_group_name  = var.name
  deployment_config_name = "CodeDeployDefault.ECSAllAtOnce"
  service_role_arn       = var.role_arn

  ecs_service {
    cluster_name = var.service.cluster
    service_name = var.service.name
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE"]
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout = "CONTINUE_DEPLOYMENT"
    }

    terminate_blue_instances_on_deployment_success {
      action                           = "TERMINATE"
      termination_wait_time_in_minutes = 5
    }
  }

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route {
        listener_arns = [var.service.listener_arn]
      }

      target_group {
        name = var.service.blue_target_group
      }

      target_group {
        name = var.service.green_target_group
      }
    }
  }
}

output "target" {
  value = {
    application = aws_codedeploy_app.api.name
    group       = aws_codedeploy_deployment_group.api.deployment_group_name
  }
}
