variable "vpc_id" {
  description = "The VPC ID"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs where ALB will be deployed"
  type        = list(string)
}

variable "target_port" {
  description = "Port on backend targets receiving traffic from the ALB (5000 for EC2, 30500 for EKS NodePort)"
  type        = number
  default     = 5000
}

variable "health_check_path" {
  description = "HTTP path for target group health checks"
  type        = string
  default     = "/health"
}
