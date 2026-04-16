data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_sns_topic" "alerts" {
  name = "app-${var.environment}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "green_high_error_rate" {
  alarm_name          = "${var.environment}-green-high-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Alarm when Green target group error rate exceeds 1%"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.codedeploy_green.arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = {
    Name        = "${var.environment}-green-high-error-rate"
    Environment = var.environment
    Severity    = "critical"
  }
}

resource "aws_cloudwatch_metric_alarm" "green_high_latency" {
  alarm_name          = "${var.environment}-green-high-latency"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 2
  alarm_description   = "Alarm when Green target group latency exceeds 2 seconds"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.codedeploy_green.arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = {
    Name        = "${var.environment}-green-high-latency"
    Environment = var.environment
    Severity    = "warning"
  }
}

resource "aws_cloudwatch_metric_alarm" "green_unhealthy_hosts" {
  alarm_name          = "${var.environment}-green-unhealthy-hosts"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Minimum"
  threshold           = 1
  alarm_description   = "Alarm when Green target group has no healthy hosts"
  treat_missing_data  = "breaching"

  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.codedeploy_green.arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = {
    Name        = "${var.environment}-green-unhealthy-hosts"
    Environment = var.environment
    Severity    = "critical"
  }
}

resource "aws_cloudwatch_metric_alarm" "blue_high_error_rate" {
  alarm_name          = "${var.environment}-blue-high-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Alarm when Blue target group error rate exceeds threshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.codedeploy_blue.arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = {
    Name        = "${var.environment}-blue-high-error-rate"
    Environment = var.environment
    Severity    = "critical"
  }
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.environment}-blue-green-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric"
        properties = {
          metrics = [
            [{ name = "HTTPCode_Target_5XX_Count", namespace = "AWS/ApplicationELB", stat = "Sum" }],
            [{ name = "TargetResponseTime", namespace = "AWS/ApplicationELB", stat = "Average" }]
          ]
          period = 60
          stat   = "Average"
          region = var.region
          title  = "Green Environment - Error Rate & Latency"
        }
      },
      {
        type = "metric"
        properties = {
          metrics = [
            [{ name = "HealthyHostCount", namespace = "AWS/ApplicationELB", stat = "Minimum" }]
          ]
          period = 60
          stat   = "Minimum"
          region = var.region
          title  = "Green - Healthy Hosts"
        }
      }
    ]
  })
}

resource "aws_cloudwatch_event_rule" "alarm_to_lambda" {
  name        = "${var.environment}-alarm-event-rule"
  description = "Route CloudWatch alarms to Lambda for auto-rollback"
  event_pattern = jsonencode({
    "source" : ["aws.cloudwatch"],
    "detail-type" : ["CloudWatch Alarm State Change"]
  })
}

resource "aws_cloudwatch_event_target" "rollback_target" {
  rule      = aws_cloudwatch_event_rule.alarm_to_lambda.name
  target_id = "rollback-target"
  arn       = aws_lambda_function.rollback_function.arn
}

resource "aws_lambda_permission" "allow_cloudwatch" {
  statement_id  = "AllowExecutionFromCloudWatch"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.rollback_function.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.alarm_to_lambda.arn
}

resource "aws_iam_role" "rollback_lambda" {
  name = "rollback-lambda-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "rollback_lambda_policy" {
  name = "rollback-lambda-policy-${var.environment}"
  role = aws_iam_role.rollback_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:ModifyListener",
          "elasticloadbalancing:DescribeListeners",
          "elasticloadbalancing:DescribeTargetGroups"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "codedeploy:GetDeploymentGroup",
          "codedeploy:StopDeployment"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_lambda_function" "rollback_function" {
  filename         = "lambda/rollback.zip"
  function_name    = "${var.environment}-auto-rollback"
  role             = aws_iam_role.rollback_lambda.arn
  handler          = "rollback.handler"
  source_code_hash = filebase64sha256("lambda/rollback.zip")
  runtime          = "nodejs18.x"
  timeout          = 300

  environment {
    variables = {
      BLUE_TG_NAME  = aws_lb_target_group.codedeploy_blue.name
      GREEN_TG_NAME = aws_lb_target_group.codedeploy_green.name
      ALB_NAME      = "app-${var.environment}-alb"
      SNS_TOPIC_ARN = aws_sns_topic.alerts.arn
    }
  }

  depends_on = [aws_cloudwatch_event_rule.alarm_to_lambda]
}
