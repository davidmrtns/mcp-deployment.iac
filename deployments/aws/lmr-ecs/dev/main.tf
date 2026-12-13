terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }

  backend "s3" {
  }
}

provider "cloudflare" {}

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
  count  = var.zone_name != "" && var.domain_name != "" ? 1 : 0
  source = "../../../../modules/aws/dns"

  zone_name   = var.zone_name
  domain_name = var.domain_name
  tags        = local.tags
}

module "cloudflare_dns" {
  count  = var.zone_name != "" && var.domain_name != "" ? 1 : 0
  source = "../../../../modules/cloudflare/dns"

  zone_id            = var.cloudflare_zone_id
  validation_options = var.zone_name != "" && var.domain_name != "" ? module.dns[0].domain_validation_options : []
  application_name   = ""
  target             = ""
  target_type        = "CNAME"
  proxied            = true
}

resource "aws_acm_certificate_validation" "mcp" {
  count                   = var.zone_name != "" && var.domain_name != "" ? 1 : 0
  certificate_arn         = module.dns[0].certificate_arn
  validation_record_fqdns = module.cloudflare_dns[0].validation_fqdns
}

module "load_balancer" {
  source = "../../../../modules/aws/load-balancer"

  name                = "${local.name}-alb"
  vpc_id              = module.networking.vpc_id
  public_subnet_ids   = module.networking.public_subnet_ids
  certificate_arn     = var.zone_name != "" && var.domain_name != "" ? aws_acm_certificate_validation.mcp[0].certificate_arn : ""
  enable_https        = var.zone_name != "" && var.domain_name != ""
  deletion_protection = var.environment == "prod"
  tags                = local.tags
}

module "cloudflare_application" {
  count  = var.manage_application_dns && var.zone_name != "" && var.domain_name != "" ? 1 : 0
  source = "../../../../modules/cloudflare/dns"

  zone_id            = var.cloudflare_zone_id
  validation_options = []
  application_name   = var.domain_name
  target             = module.load_balancer.alb_dns_name
  target_type        = "CNAME"
  proxied            = true
}

module "cloudfront" {
  source = "../../../../modules/aws/cloudfront"

  name         = "${local.name}-mcp"
  alb_dns_name = module.load_balancer.alb_dns_name
  tags         = local.tags
}

module "mcp_service" {
  for_each = local.servers
  source   = "../../../../modules/aws/mcp-service"

  name_prefix           = local.name
  server_name           = each.key
  image                 = each.value.image
  cpu                   = each.value.cpu
  memory                = each.value.memory
  desired_count         = each.value.desired_count
  container_port        = try(each.value.container_port, 8080)
  health_check_path     = try(each.value.health_check_path, "/health")
  path_prefix           = each.value.path_prefix
  listener_priority     = 100 + (index(sort(keys(local.servers)), each.key) * 10)
  aws_region            = var.aws_region
  vpc_id                = module.networking.vpc_id
  private_subnet_ids    = module.networking.private_subnet_ids
  cluster_arn           = module.ecs_cluster.cluster_arn
  alb_security_group_id = module.load_balancer.alb_security_group_id
  http_listener_arn     = module.load_balancer.http_listener_arn
  https_listener_arn    = module.load_balancer.https_listener_arn
  enable_http_routes    = var.zone_name == "" || var.domain_name == ""
  enable_https_routes   = var.zone_name != "" && var.domain_name != ""
  environment = merge(try(each.value.environment, {}), {
    ALLOWED_HOSTS = join(",", distinct(compact([
      module.load_balancer.alb_dns_name,
      module.cloudfront.domain_name,
      var.domain_name,
      "localhost",
      "127.0.0.1"
    ])))
    ALLOWED_ORIGINS = join(",", distinct(compact([
      var.domain_name != "" ? "https://${var.domain_name}" : "",
      "https://${module.cloudfront.domain_name}",
      "http://localhost:6274",
      "http://127.0.0.1:6274"
    ])))
  })
  secret_environment                = try(each.value.secrets, {})
  repository_credentials_secret_arn = try(each.value.registry_credentials_secret_arn, var.repository_credentials_secret_arn)
  enable_execute_command            = var.enable_execute_command
  tags                              = local.tags
}

