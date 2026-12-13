terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }

  backend "s3" {
  }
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

provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      Company     = var.company_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "mcp-infrastructure"
    }
  }
}

provider "cloudflare" {}

locals {
  name   = "${var.company_name}-${var.environment}-advbox"
  config = yamldecode(file("${path.module}/mcp-servers.yaml"))
  server = local.config.servers.advbox
  source_image_tag = element(
    reverse(split(":", local.server.image)),
    0
  )
  lambda_image_tag = "${local.source_image_tag}-amd64-single"
  tags = {
    Company     = var.company_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "lambda" {
  source = "../../../../modules/aws/lambda-function"

  function_name       = local.name
  image_uri           = "${module.ecr.repository_url}@${data.aws_ecr_image.lambda.image_digest}"
  ecr_repository_name = module.ecr.repository_name
  region              = var.aws_region
  memory_size         = var.lambda_memory_size
  timeout             = var.lambda_timeout
  log_retention_days  = var.log_retention_days
  environment_variables = merge(local.server.environment, {
    ALLOWED_HOSTS   = join(",", compact([var.domain_name, var.lambda_url_hostname]))
    ALLOWED_ORIGINS = "https://${var.domain_name}"
    MCP_AUTH_TOKENS = var.mcp_auth_tokens
  })
  tags = local.tags
}

module "lambda_https" {
  source = "../../../../modules/aws/lambda-cloudfront"

  name                    = local.name
  domain_name             = var.domain_name
  lambda_function_url     = module.lambda.function_url
  validation_record_fqdns = module.cloudflare_certificate_validation.validation_fqdns
  tags                    = local.tags

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }
}

module "ecr" {
  source = "../../../../modules/aws/ecr"

  repository_name = local.name
  immutable_tags  = true
  tags            = local.tags
}

resource "terraform_data" "lambda_image" {
  triggers_replace = {
    source_image = local.server.image
    target_image = "${module.ecr.repository_url}:${local.lambda_image_tag}"
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      docker_config="$(mktemp -d)"
      cleanup() {
        rm -f "$docker_config/config.json"
        rmdir "$docker_config"
      }
      trap cleanup EXIT
      export DOCKER_CONFIG="$docker_config"

      aws ecr get-login-password --region "$AWS_REGION" |
        docker login --username AWS --password-stdin "$ECR_REGISTRY"
      docker pull --platform linux/amd64 "$SOURCE_IMAGE"
      docker tag "$SOURCE_IMAGE" "$TARGET_IMAGE"
      docker image push --platform linux/amd64 "$TARGET_IMAGE"
    EOT

    environment = {
      AWS_REGION   = var.aws_region
      ECR_REGISTRY = element(split("/", module.ecr.repository_url), 0)
      SOURCE_IMAGE = local.server.image
      TARGET_IMAGE = "${module.ecr.repository_url}:${local.lambda_image_tag}"
    }
  }

  depends_on = [module.ecr]
}

data "aws_ecr_image" "lambda" {
  repository_name = module.ecr.repository_name
  image_tag       = local.lambda_image_tag
  depends_on      = [terraform_data.lambda_image]
}

module "cloudflare_certificate_validation" {
  source = "../../../../modules/cloudflare/dns"

  zone_id            = var.cloudflare_zone_id
  validation_options = module.lambda_https.certificate_domain_validation_options
  application_name   = ""
  target             = ""
  target_type        = "CNAME"
  proxied            = false
}

module "cloudflare_application" {
  source = "../../../../modules/cloudflare/dns"

  zone_id            = var.cloudflare_zone_id
  validation_options = []
  application_name   = var.domain_name
  target             = module.lambda_https.cloudfront_domain_name
  target_type        = "CNAME"
  proxied            = false
}

moved {
  from = aws_ecr_repository_policy.lambda
  to   = module.lambda.aws_ecr_repository_policy.this
}

moved {
  from = aws_cloudwatch_log_group.advbox
  to   = module.lambda.aws_cloudwatch_log_group.this
}

moved {
  from = aws_iam_role.lambda
  to   = module.lambda.aws_iam_role.execution
}

moved {
  from = aws_iam_role_policy_attachment.lambda_logs
  to   = module.lambda.aws_iam_role_policy_attachment.logs
}

moved {
  from = aws_lambda_function.advbox
  to   = module.lambda.aws_lambda_function.this
}

moved {
  from = aws_lambda_function_url.advbox
  to   = module.lambda.aws_lambda_function_url.this
}

moved {
  from = aws_lambda_permission.function_url
  to   = module.lambda.aws_lambda_permission.function_url
}

moved {
  from = aws_lambda_permission.function_url_invoke
  to   = module.lambda.aws_lambda_permission.function_url_invoke
}

moved {
  from = aws_acm_certificate.cloudfront
  to   = module.lambda_https.aws_acm_certificate.this
}

moved {
  from = aws_acm_certificate_validation.cloudfront
  to   = module.lambda_https.aws_acm_certificate_validation.this
}

moved {
  from = aws_cloudfront_distribution.lambda
  to   = module.lambda_https.aws_cloudfront_distribution.this
}
