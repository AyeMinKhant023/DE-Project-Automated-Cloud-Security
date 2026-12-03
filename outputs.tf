output "application_url" {
  description = "Public URL to access the application via the Application Load Balancer"
  value       = "http://${module.alb.alb_dns_name}"
}

output "alb_dns_name" {
  description = "Direct DNS name of the ALB"
  value       = module.alb.alb_dns_name
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_app_subnet_ids" {
  description = "List of private app subnet IDs"
  value       = module.vpc.private_app_subnet_ids
}

output "private_db_subnet_ids" {
  description = "List of private database subnet IDs"
  value       = module.vpc.private_db_subnet_ids
}

output "db_subnet_group_name" {
  description = "The RDS DB subnet group name"
  value       = module.vpc.db_subnet_group_name
}

output "web_acl_arn" {
  description = "The ARN of the WAF WebACL protecting the ALB"
  value       = module.waf.web_acl_arn
}

output "rds_kms_key_arn" {
  description = "Customer Managed Key ARN encrypting RDS storage"
  value       = module.kms.key_arn
}

output "db_endpoint" {
  description = "RDS MySQL connection endpoint"
  value       = module.database.db_endpoint
}

output "remediation_lambda_name" {
  description = "Name of the Phase 7 WAF auto-remediation Lambda function"
  value       = module.remediation.lambda_function_name
}

output "remediation_log_group" {
  description = "CloudWatch Log Group for Phase 7 WAF auto-remediation"
  value       = module.remediation.log_group_name
}

output "eks_cluster_name" {
  description = "Name of the Amazon EKS cluster (null when enable_eks is false)"
  value       = try(module.eks[0].cluster_name, null)
}

output "eks_update_kubeconfig_cmd" {
  description = "Command to configure local kubectl access for the EKS cluster"
  value       = var.enable_eks ? "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks[0].cluster_name}" : null
}
