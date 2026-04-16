output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.main.dns_name
}

output "alb_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  value       = aws_lb.main.zone_id
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.main.arn
}

output "blue_target_group_arn" {
  description = "ARN of the Blue Target Group"
  value       = aws_lb_target_group.blue.arn
}

output "green_target_group_arn" {
  description = "ARN of the Green Target Group"
  value       = aws_lb_target_group.green.arn
}

output "codedeploy_blue_target_group_arn" {
  description = "ARN of the CodeDeploy Blue Target Group"
  value       = aws_lb_target_group.codedeploy_blue.arn
}

output "codedeploy_green_target_group_arn" {
  description = "ARN of the CodeDeploy Green Target Group"
  value       = aws_lb_target_group.codedeploy_green.arn
}

output "codedeploy_app_name" {
  description = "Name of the CodeDeploy Application"
  value       = aws_codedeploy_app.main.name
}

output "codedeploy_deployment_group_name" {
  description = "Name of the CodeDeploy Deployment Group"
  value       = aws_codedeploy_deployment_group.main.deployment_group_name
}

output "codedeploy_role_arn" {
  description = "ARN of the CodeDeploy IAM Role"
  value       = aws_iam_role.codedeploy.arn
}

output "http_listener_arn" {
  description = "ARN of the HTTP Listener"
  value       = aws_lb_listener.http.arn
}
