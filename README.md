# MCP Infrastructure

Reusable AWS infrastructure for running independent MCP servers for one or more companies and environments.

## Architecture decisions

- AWS is the first and currently only supported provider.
- ECS Fargate runs one ECS service per MCP server.
- Container images come from GHCR.
- A shared Application Load Balancer provides HTTPS and path-based routing.
- Route 53, DNS delegation data, ACM certificates, and certificate validation are provisioned by Terraform.
- Terraform state is isolated per company and environment.
- GitHub Actions uses AWS OIDC; static AWS credentials are not stored in GitHub or the repository.
- A first deployment does not require an existing DNS zone or TLS certificate in the customer account.

## Repository structure

- `modules/aws/networking`: VPC, public/private subnets, Internet/NAT gateways, and routes.
- `modules/aws/ecs-cluster`: ECS Fargate cluster.
- `modules/aws/load-balancer`: public ALB, HTTP-to-HTTPS redirect, and HTTPS listener.
- `modules/aws/dns`: Route 53 hosted zone, ACM certificate, and DNS validation records.
- `modules/aws/mcp-service`: ECS task definition/service, CloudWatch logs, GHCR credentials, target group, security group, and ALB listener rule.
- `deployments/aws/lmr/dev|prod`: company and environment-specific configuration.

`modules/aws/ecr` remains as an optional legacy module. The current architecture does not require or create ECR repositories.

## Server configuration

Every deployment reads `mcp-servers.yaml`. Each entry creates an independent ECS service:

```yaml
servers:
  jira:
    image: "ghcr.io/my-organization/mcp-jira:1.0.0"
    cpu: 256
    memory: 512
    desired_count: 1
    container_port: 8080
    path_prefix: /jira/mcp
    health_check_path: /health
```

Supported operational fields are:

- `image`: immutable GHCR image tag or digest.
- `cpu` and `memory`: ECS task sizing.
- `desired_count`: initial service task count.
- `container_port`: container listening port; default is `8080`.
- `path_prefix`: MCP route under the shared ALB.
- `health_check_path`: ALB health-check path; default is `/health`.
- `environment`: non-sensitive container environment variables.
- `secrets`: environment-variable names mapped to Secrets Manager ARNs.
- `registry_credentials_secret_arn`: optional GHCR credentials for this server.

Updating or adding an entry only changes the corresponding ECS service. It does not recreate shared networking, the cluster, or the ALB.

Avoid mutable tags such as `latest`. A semantic version or immutable image digest is recommended.

## Environment variables and secrets

Use `environment` for non-sensitive values:

```yaml
servers:
  jira:
    environment:
      LOG_LEVEL: info
      MCP_TRANSPORT: streamable-http
```

Use `secrets` for references to AWS Secrets Manager values:

```yaml
servers:
  jira:
    secrets:
      JIRA_TOKEN: arn:aws:secretsmanager:sa-east-1:123456789012:secret:mcp-jira/token
```

Never place secret values or complete credential payloads in YAML or Git. Terraform passes only the ARN to ECS, and ECS retrieves the value at task startup.

GitHub Secrets may be used to synchronize secret values into AWS Secrets Manager during a deploy, or to supply pre-existing secret ARNs. Store the resulting application secrets in AWS Secrets Manager and keep customer-specific values in separate GitHub Environments.

## GHCR authentication

Public GHCR images require no registry credentials.

For private images, create a Secrets Manager secret in the customer AWS account with JSON in ECS private-registry format:

```json
{"username":"github-user","password":"github-token"}
```

Then reference it at deployment level:

```hcl
repository_credentials_secret_arn = "arn:aws:secretsmanager:sa-east-1:123456789012:secret:ghcr-auth"
```

Alternatively, reference it for only one MCP server:

```yaml
servers:
  jira:
    registry_credentials_secret_arn: arn:aws:secretsmanager:sa-east-1:123456789012:secret:ghcr-auth
```

A server-level `registry_credentials_secret_arn` takes precedence over the deployment-level `repository_credentials_secret_arn`.

The ECS execution role receives permission only for the configured registry secret ARN and, where applicable, application secret ARNs.

## Route 53 and TLS

For testing without a domain, leave `zone_name` and `domain_name` empty. Terraform omits Route 53 and ACM, creates a CloudFront Distribution with a built-in HTTPS endpoint, and exposes the MCP routes through it.

The DNS module creates:

1. A public hosted zone for `zone_name`.
2. An ACM certificate for `domain_name`.
3. DNS records required to validate the ACM certificate.
4. A certificate-validation resource so the ALB receives a validated ARN.

The deployment also creates an A alias record from `domain_name` to the ALB.

Required DNS variables:

- `zone_name`: apex hosted zone, for example `company.com`.
- `domain_name`: MCP hostname, for example `mcp.company.com`.

After apply, add the `route53_name_servers` output to the domain registrar. If the customer already uses an externally managed registrar or DNS provider, delegate the hosted zone or copy the required DNS records as appropriate.

The ACM certificate and ALB must use the same AWS region.

## HTTPS without a custom domain

Terraform also creates a CloudFront Distribution whose `*.cloudfront.net` hostname provides HTTPS automatically. No ACM certificate or Route 53 zone is required.

CloudFront forwards MCP-compatible methods and headers to the HTTP ALB origin. It disables caching and forwards viewer headers so MCP initialization and streaming requests reach ECS directly.

After apply, use:

```bash
terraform output -raw cloudfront_https_url
terraform output -raw cloudfront_domain_name
```

Test the MCP health route:

```bash
curl -i "https://d111111abcdef8.cloudfront.net/health/ready"
```

The deployment automatically adds the CloudFront and ALB hostnames to `ALLOWED_HOSTS` and the CloudFront HTTPS URL to `ALLOWED_ORIGINS` for every MCP service.

CloudFront is intended as the temporary test endpoint. A custom domain with ACM and Route 53 is recommended for stable production URLs.

## Deployment variables

Terraform variables currently defined by both `dev` and `prod` deployments:

- `aws_region`: AWS region; default `sa-east-1`.
- `environment`: deployment environment; default `dev` or `prod`.
- `company_name`: company identifier; default `lmr`.
- `vpc_cidr`: VPC CIDR; dev defaults to `10.20.0.0/16`, prod to `10.21.0.0/16`.
- `zone_name`: optional Route 53 apex zone; leave empty for HTTP-only testing.
- `domain_name`: optional complete MCP hostname; leave empty for HTTP-only testing.
- `repository_credentials_secret_arn`: optional GHCR registry credential ARN.
- `enable_nat_gateway`: creates the NAT gateway; default `true`.
- `enable_execute_command`: enables ECS Exec; default `false`.

Before the first deploy, replace placeholders in:

- `deployments/aws/lmr/dev/backend.hcl`
- `deployments/aws/lmr/prod/backend.hcl`
- `deployments/aws/lmr/dev/mcp-servers.yaml`
- `deployments/aws/lmr/prod/mcp-servers.yaml`

Replace `ORGANIZATION` in the GHCR image names and add real immutable image tags or digests.

## Terraform state

Each company and environment must use an independent backend key:

```text
company-a/dev/terraform.tfstate
company-a/prod/terraform.tfstate
company-b/dev/terraform.tfstate
company-b/prod/terraform.tfstate
```

A customer AWS account or, at minimum, a dedicated bucket and lock table should isolate clients. The backend files declare the region, bucket, lock table, encryption, and state key.

Bootstrap the S3 bucket and DynamoDB table before running `terraform init`. Never use a shared state or lock table between customers.

## Manual deployment

```bash
cd deployments/aws/lmr/dev
terraform init -backend-config=backend.hcl
terraform validate
terraform plan \
  -var="zone_name=company.com" \
  -var="domain_name=mcp.company.com"
terraform apply
```

The DNS outputs include the hosted zone ID, name servers, and validated certificate ARN.

## GitHub Actions

Use separate GitHub Environments for each company and environment, for example:

- `company-a-dev`
- `company-a-prod`
- `company-b-dev`
- `company-b-prod`

Configure each Environment with:

### Variables

- `AWS_REGION`: AWS region.
- `COMPANY_NAME`: company identifier.
- `VPC_CIDR`: environment VPC CIDR.
- `ZONE_NAME`: Route 53 apex zone.
- `DOMAIN_NAME`: full MCP hostname.
- `ENABLE_NAT_GATEWAY`: `true` or `false`.
- `ENABLE_EXECUTE_COMMAND`: `true` or `false`.

### Secrets

- `AWS_TERRAFORM_ROLE_ARN`: customer IAM role trusted through GitHub OIDC.
- `GHCR_CREDENTIALS_SECRET_ARN`: optional Secrets Manager ARN containing private GHCR credentials.
- Application secret values: store or synchronize these separately in AWS Secrets Manager, not in the Terraform YAML.

The Plan and Apply workflows pass the AWS region, company name, VPC CIDR, Route 53 names, NAT/ECS settings, and optional GHCR secret ARN to Terraform.

Recommended protections:

- Configure the Terraform role independently for every customer account.
- Require approval for the `prod` environment.
- Restrict OIDC to the infrastructure repository and approved branches/tags.
- Limit the Terraform role and ECS execution roles to required resources.
- Never share repository secrets between customers.

## Backend variables in GitHub

Backend values are not Terraform variables. Configure `bucket`, `key`, `region`, `dynamodb_table`, and `encrypt` in each deployment's `backend.hcl` before deployment, or generate the backend configuration in CI from environment-specific secrets.

## Validation

After applying:

```bash
curl -i https://mcp.company.com/health
curl -i https://mcp.company.com/jira/mcp
```

Confirm the HTTP behavior required by the MCP transport, including POST and, where applicable, GET and DELETE. Use a separate unauthenticated health endpoint when possible.
