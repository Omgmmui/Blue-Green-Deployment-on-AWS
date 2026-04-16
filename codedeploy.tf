data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_iam_role" "codedeploy" {
  name = "codedeploy-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "codedeploy.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "codedeploy" {
  role       = aws_iam_role.codedeploy.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRole"
}

resource "aws_lb_target_group" "codedeploy_blue" {
  name     = "app-${var.environment}-codedeploy-blue"
  port     = var.blue_instance_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200-399"
  }
}

resource "aws_lb_target_group" "codedeploy_green" {
  name     = "app-${var.environment}-codedeploy-green"
  port     = var.green_instance_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200-399"
  }
}

resource "aws_launch_template" "main" {
  name_prefix   = "lt-${var.environment}-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  vpc_security_group_ids = var.security_groups

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_group" "blue" {
  name                      = "asg-${var.environment}-blue"
  vpc_zone_identifier       = var.subnet_ids
  target_group_arns         = [aws_lb_target_group.codedeploy_blue.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300
  min_size                  = var.min_size
  max_size                  = var.max_size
  desired_capacity          = var.desired_capacity

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "asg-${var.environment}-blue"
    propagate_at_launch = true
  }

  tag {
    key                 = "CodeDeploy"
    value               = "blue"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [min_size, max_size, desired_capacity]
  }
}

resource "aws_autoscaling_group" "green" {
  name                      = "asg-${var.environment}-green"
  vpc_zone_identifier       = var.subnet_ids
  target_group_arns         = [aws_lb_target_group.codedeploy_green.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300
  min_size                  = 0
  max_size                  = var.max_size
  desired_capacity          = 0

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "asg-${var.environment}-green"
    propagate_at_launch = true
  }

  tag {
    key                 = "CodeDeploy"
    value               = "green"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [min_size, max_size, desired_capacity]
  }
}

resource "aws_codedeploy_app" "main" {
  name             = "app-${var.environment}-codedeploy"
  compute_platform = "Server"
}

resource "aws_codedeploy_deployment_group" "main" {
  app_name               = aws_codedeploy_app.main.name
  deployment_group_name  = "dg-${var.environment}-blue-green"
  deployment_config_name = "CodeDeployDefault.AllAtOnce"

  service_role_arn = aws_iam_role.codedeploy.arn

  autoscaling_groups = [
    aws_autoscaling_group.blue.name
  ]

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout = "CONTINUE_DEPLOYMENT"
    }

    green_fleet_provisioning_option {
      action = "DISCOVER_EXISTING"
    }

    terminate_blue_instances_on_deployment_success {
      action                           = "TERMINATE"
      termination_wait_time_in_minutes = 5
    }
  }

  load_balancer_info {
    target_group_info {
      name = aws_lb_target_group.codedeploy_blue.name
    }

    target_group_info {
      name = aws_lb_target_group.codedeploy_green.name
    }
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_REQUEST"]
  }

  ec2_tag_filter {
    key   = "CodeDeploy"
    type  = "KEY_AND_VALUE"
    value = ""
  }

  lifecycle {
    ignore_changes = [autoscaling_groups]
  }
}
