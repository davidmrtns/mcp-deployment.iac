terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {}
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Company     = var.company_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "mcp-infrastructure"
    }
  }
}

locals {
  name    = "${var.company_name}-${var.environment}"
  config  = yamldecode(file("${path.module}/mcp-servers.yaml"))
  servers = local.config.servers
  tags = {
    Company     = var.company_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "networking" {
  source = "../../../../modules/aws/networking"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  enable_nat_gateway = var.enable_nat_gateway
  tags               = local.tags
}

module "ecs_cluster" {
  source = "../../../../modules/aws/ecs-cluster"

  name               = "${local.name}-mcp"
  container_insights = true
  tags               = local.tags
}

module "dns" {
  source = "../../../../modules/aws/dns"

  zone_name   = var.zone_name
  domain_name = var.domain_name
  tags        = local.tags
}

module "load_balancer" {
  source = "../../../../modules/aws/load-balancer"

  name                = "${local.name}-alb"
  vpc_id              = module.networking.vpc_id
  public_subnet_ids   = module.networking.public_subnet_ids
  certificate_arn     = module.dns.certificate_arn
  deletion_protection = var.environment == "prod"
  tags                = local.tags
}

module "mcp_service" {
  for_each = local.servers
  source   = "../../../../modules/aws/mcp-service"

  name_prefix                       = local.name
  server_name                       = each.key
  image                             = each.value.image
  cpu                               = each.value.cpu
  memory                            = each.value.memory
  desired_count                     = each.value.desired_count
  container_port                    = try(each.value.container_port, 8080)
  health_check_path                 = try(each.value.health_check_path, "/health")
  path_prefix                       = each.value.path_prefix
  listener_priority                 = 100 + (index(sort(keys(local.servers)), each.key) * 10)
  aws_region                        = var.aws_region
  vpc_id                            = module.networking.vpc_id
  private_subnet_ids                = module.networking.private_subnet_ids
  cluster_arn                       = module.ecs_cluster.cluster_arn
  alb_security_group_id             = module.load_balancer.alb_security_group_id
  https_listener_arn                = module.load_balancer.https_listener_arn
  environment                       = try(each.value.environment, {})
  secret_environment                = try(each.value.secrets, {})
  repository_credentials_secret_arn = try(each.value.registry_credentials_secret_arn, var.repository_credentials_secret_arn)
  enable_execute_command            = var.enable_execute_command
  tags                              = local.tags
}

resource "aws_route53_record" "mcp" {
  zone_id = module.dns.zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = module.load_balancer.alb_dns_name
    zone_id                = module.load_balancer.alb_zone_id
    evaluate_target_health = true
  }
}
