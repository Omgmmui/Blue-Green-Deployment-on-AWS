terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# Data source to get default VPC and subnets if needed
data "aws_vpc" "default" {
  default = var.vpc_id == "vpc-xxxxxxxx" ? true : false
  id      = var.vpc_id != "vpc-xxxxxxxx" ? var.vpc_id : null
}

# Security Group for ALB
resource "aws_security_group" "alb_sg" {
  name        = "alb-security-group"
  description = "Security group for Application Load Balancer"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from internet"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP from internet"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All outbound traffic"
  }

  tags = {
    Name = "alb-security-group"
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "app-${var.environment}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = concat([aws_security_group.alb_sg.id], var.security_groups)
  subnets            = var.subnet_ids

  enable_deletion_protection = false

  tags = {
    Environment = var.environment
    Name        = "app-${var.environment}-alb"
  }
}

# Blue Target Group
resource "aws_lb_target_group" "blue" {
  name     = "blue-target-group"
  port     = var.blue_instance_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = var.health_check_interval
    path                = var.health_check_path
    protocol            = "HTTP"
    matcher             = "200-399"
  }

  tags = {
    Name        = "blue-target-group"
    Color       = "blue"
    Environment = var.environment
  }
}

# Green Target Group
resource "aws_lb_target_group" "green" {
  name     = "green-target-group"
  port     = var.green_instance_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = var.health_check_interval
    path                = var.health_check_path
    protocol            = "HTTP"
    matcher             = "200-399"
  }

  tags = {
    Name        = "green-target-group"
    Color       = "green"
    Environment = var.environment
  }
}

# HTTP Listener - Routes 100% to Blue (default)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.blue.arn
  }
}

# HTTPS Listener (optional - uncomment if you have certificates)
# resource "aws_lb_listener" "https" {
#   load_balancer_arn = aws_lb.main.arn
#   port              = "443"
#   protocol          = "HTTPS"
#   ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
#   certificate_arn   = "arn:aws:acm:us-east-1:123456789012:certificate/xxxxx"
#
#   default_action {
#     type             = "forward"
#     target_group_arn = aws_lb_target_group.blue.arn
#   }
# }
