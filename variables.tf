variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "key_name" {
  description = "Key pair name for EC2 instances"
  type        = string
  default     = "my-project-key"
}

variable "db_password" {
  description = "The password for the RDS instance"
  type        = string
  sensitive   = true
}

variable "enable_eks" {
  description = "Deploy the Flask app on Amazon EKS (Phase 6) instead of legacy EC2 ASG"
  type        = bool
  default     = true
}

variable "app_image" {
  description = "Container image URI for the hardened Flask application"
  type        = string
  default     = "ghcr.io/ayeminkhant023/de-project-app:latest"
}
