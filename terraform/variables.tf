variable "project_name" {
  description = "Prefix used in resource names and tags."
  type        = string
  default     = "scalable-webapp"
}

variable "environment" {
  description = "Environment suffix used in resource names and tags."
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "Region for the VPC, EC2, ALB, RDS, WAF and CloudWatch resources."
  type        = string
  default     = "eu-north-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Two public subnet CIDRs, one per Availability Zone."
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.1.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "Provide exactly two public subnet CIDRs."
  }
}

variable "private_subnet_cidrs" {
  description = "Two private subnet CIDRs, one per Availability Zone."
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24"]

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "Provide exactly two private subnet CIDRs."
  }
}

variable "single_nat_gateway" {
  description = "Use one NAT Gateway instead of one per AZ (cheaper, not AZ-resilient)."
  type        = bool
  default     = false
}

variable "instance_type" {
  description = "EC2 instance type for the application Auto Scaling group."
  type        = string
  default     = "t3.micro"
}

variable "asg_min" {
  description = "Minimum number of application instances."
  type        = number
  default     = 2
}

variable "asg_desired" {
  description = "Initial number of application instances."
  type        = number
  default     = 2
}

variable "asg_max" {
  description = "Maximum number of application instances."
  type        = number
  default     = 4

  validation {
    condition     = var.asg_min >= 1 && var.asg_min <= var.asg_desired && var.asg_desired <= var.asg_max
    error_message = "Require 1 <= asg_min <= asg_desired <= asg_max."
  }
}

variable "db_engine_version" {
  description = "PostgreSQL major version for RDS."
  type        = string
  default     = "16"
}

variable "db_instance_class" {
  description = "RDS instance class. db.t3.micro is appropriate for the course."
  type        = string
  default     = "db.t3.micro"
}

variable "alb_allowed_cidr" {
  description = "CIDR allowed to reach the ALB directly on port 80 (the only entry point in this deployment). Empty disables public access."
  type        = string
  default     = ""
}

variable "db_name" {
  description = "Initial database name created by RDS."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "RDS master username. The password is managed by RDS in Secrets Manager."
  type        = string
  default     = "appuser"
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GB."
  type        = number
  default     = 20
}

variable "app_repo_url" {
  description = "Public GitHub repository URL cloned by each EC2 instance."
  type        = string
}

variable "app_branch" {
  description = "Git branch cloned by each EC2 instance."
  type        = string
  default     = "main"
}

variable "alert_email" {
  description = "Email address subscribed to the SNS alerts topic. Empty disables the subscription."
  type        = string
  default     = ""
}

variable "enable_step_scaling" {
  description = "Enable the ALB RequestCountPerTarget step scaling policy."
  type        = bool
  default     = true
}

