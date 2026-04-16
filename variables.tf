variable "environment" {
  default = "prod"
}

variable "region" {
  default = "us-east-1"
}

variable "vpc_id" {
  description = "VPC ID for the ALB"
  default     = "vpc-xxxxxxxx" # Replace with your VPC ID
}

variable "subnet_ids" {
  description = "Subnet IDs for the ALB"
  type        = list(string)
  default     = ["subnet-xxxxxxxx", "subnet-yyyyyyyy"] # Replace with your subnet IDs
}

variable "security_groups" {
  description = "Security group IDs for the ALB"
  type        = list(string)
  default     = ["sg-xxxxxxxx"] # Replace with your security group ID
}

variable "blue_instance_port" {
  default = 80
}

variable "green_instance_port" {
  default = 80
}

variable "health_check_path" {
  default = "/"
}

variable "health_check_interval" {
  default = 30
}

variable "ami_id" {
  description = "AMI ID for EC2 instances"
  default     = "ami-xxxxxxxxxxx" # Replace with your AMI ID
}

variable "instance_type" {
  default = "t3.micro"
}

variable "min_size" {
  default = 1
}

variable "max_size" {
  default = 4
}

variable "desired_capacity" {
  default = 1
}

variable "blue_instance_id" {
  description = "Instance ID for blue environment"
  default     = "i-xxxxxxxxxxxxx"
}

variable "green_instance_id" {
  description = "Instance ID for green environment"
  default     = "i-yyyyyyyyyyyyy"
}

variable "alert_email" {
  description = "Email address for CloudWatch alerts"
  default     = "alerts@example.com"
}
