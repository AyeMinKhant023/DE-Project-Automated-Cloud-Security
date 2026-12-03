variable "cluster_name" {
  description = "Name of the Amazon EKS cluster"
  type        = string
  default     = "de-project-eks"
}

variable "kubernetes_version" {
  description = "Kubernetes control plane version for EKS"
  type        = string
  default     = "1.31"
}

variable "private_app_subnet_ids" {
  description = "Private application subnet IDs across multiple AZs for EKS control plane and worker nodes"
  type        = list(string)
}

variable "alb_security_group_id" {
  description = "Security Group ID of the public Application Load Balancer"
  type        = string
}

variable "target_group_arn" {
  description = "ARN of the ALB Target Group to register the EKS worker ASG with"
  type        = string
}

variable "db_security_group_id" {
  description = "Security Group ID of the RDS MySQL instance"
  type        = string
}

variable "node_port" {
  description = "Kubernetes NodePort exposed on worker nodes for the Flask Service"
  type        = number
  default     = 30500
}

variable "node_instance_types" {
  description = "EC2 instance types for the EKS managed node group"
  type        = list(string)
  default     = ["t3.small"]
}

variable "desired_size" {
  description = "Desired number of EKS worker nodes"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Minimum number of EKS worker nodes"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of EKS worker nodes"
  type        = number
  default     = 3
}
