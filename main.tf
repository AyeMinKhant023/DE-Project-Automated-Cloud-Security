provider "aws" {
  region = var.aws_region
}

provider "kubernetes" {
  host                   = try(module.eks[0].cluster_endpoint, null)
  cluster_ca_certificate = try(base64decode(module.eks[0].cluster_certificate_authority_data), null)
  dynamic "exec" {
    for_each = var.enable_eks ? [1] : []
    content {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.eks[0].cluster_name, "--region", var.aws_region]
    }
  }
}

# 1. VPC Module (6 Subnets across 2 AZs, NAT, IGW, Route Tables, DB Subnet Group)
module "vpc" {
  source = "./modules/vpc"
}

# 2. ALB Module (Public Load Balancer + Target Group on EKS NodePort 30500 or EC2 Port 5000)
module "alb" {
  source            = "./modules/alb"
  vpc_id            = module.vpc.vpc_id
  public_subnet_ids = module.vpc.public_subnet_ids
  target_port       = var.enable_eks ? 30500 : 5000
  health_check_path = "/health"
}

# 3. ASG Module (Legacy EC2 fallback when enable_eks = false)
module "asg" {
  count                  = var.enable_eks ? 0 : 1
  source                 = "./modules/asg"
  vpc_id                 = module.vpc.vpc_id
  private_app_subnet_ids = module.vpc.private_app_subnet_ids
  alb_security_group_id  = module.alb.alb_security_group_id
  target_group_arn       = module.alb.target_group_arn
  key_name               = var.key_name
}

# 4. WAF Module (Edge Perimeter Hardening for ALB)
module "waf" {
  source  = "./modules/waf"
  alb_arn = module.alb.alb_arn
}

# 5. KMS Module (Cryptographic Data Governance - CMK with Auto Rotation)
module "kms" {
  source = "./modules/kms"
}

# 6. Database Module (Encrypted RDS MySQL in Air-Gapped DB Subnets)
module "database" {
  source                = "./modules/database"
  vpc_id                = module.vpc.vpc_id
  db_subnet_group_name  = module.vpc.db_subnet_group_name
  enable_ec2_app_access = !var.enable_eks
  app_security_group_id = try(module.asg[0].app_security_group_id, "")
  db_password           = var.db_password
  kms_key_arn           = module.kms.key_arn
}

# 7. Remediation Module (Phase 7: Event-Driven WAF Drift Auto-Remediation)
module "remediation" {
  source       = "./modules/remediation"
  web_acl_arn  = module.waf.web_acl_arn
  web_acl_id   = module.waf.web_acl_id
  web_acl_name = module.waf.web_acl_name
}

# 8. EKS Module (Phase 6: Managed Kubernetes Compute in Private Subnets)
module "eks" {
  count                  = var.enable_eks ? 1 : 0
  source                 = "./modules/eks"
  private_app_subnet_ids = module.vpc.private_app_subnet_ids
  alb_security_group_id  = module.alb.alb_security_group_id
  target_group_arn       = module.alb.target_group_arn
  db_security_group_id   = module.database.db_security_group_id
}
