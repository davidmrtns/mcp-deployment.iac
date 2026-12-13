# LMR Lambda deployment

This deployment runs the Advbox MCP container as an AWS Lambda image. A
CloudFront distribution provides HTTPS on `mcp.davidmrtns.dev`, with an ACM
certificate issued in `us-east-1`. CloudFront forwards requests to the Lambda
Function URL. The function URL itself remains directly reachable, so MCP
requests must still include the application token. The server validates Host
values exactly; after the first apply, add the generated Function URL hostname
to `lambda_url_hostname` and apply again. The ECS deployment remains available
in [`../lmr-ecs`](../lmr-ecs).

The AWS resources are composed from reusable modules under `modules/aws`:
`lambda-function` manages the Lambda runtime and permissions, while
`lambda-cloudfront` manages the ACM certificate and HTTPS distribution. The
existing Terraform state is preserved by `moved` blocks in the dev stack; its
plan should report address moves rather than destroy/recreate those resources.

## GitHub Actions configuration

Create GitHub Environments named `lmr-ecs-dev` and `lmr-lambda-dev`. In each
environment, define:

- Variable `AWS_REGION` for the deployment's AWS region.
- Variable `TF_VARS_JSON` containing that deployment's non-secret Terraform
  variables as a JSON object.
- Secrets `AWS_TERRAFORM_ROLE_ARN` and `CLOUDFLARE_API_TOKEN`.
- Secret `TF_SECRETS_JSON` containing sensitive Terraform variables as a JSON
  object.

Use Terraform variable names without the `TF_VAR_` prefix. The workflow supplies
`aws_region` from `AWS_REGION` and `environment` from the selected workflow
input, so do not include either in the JSON objects.

Example `TF_VARS_JSON` for `lmr-ecs-dev`:

```json
{
  "company_name": "lmr",
  "vpc_cidr": "10.20.0.0/16",
  "zone_name": "davidmrtns.dev",
  "domain_name": "mcp.davidmrtns.dev",
  "cloudflare_zone_id": "REPLACE_WITH_CLOUDFLARE_ZONE_ID",
  "manage_application_dns": false,
  "enable_nat_gateway": true,
  "enable_execute_command": false,
  "repository_credentials_secret_arn": ""
}
```

`TF_SECRETS_JSON` for ECS can be `{}` if no sensitive Terraform inputs are
needed.

Example `TF_VARS_JSON` for `lmr-lambda-dev`:

```json
{
  "company_name": "lmr",
  "domain_name": "mcp.davidmrtns.dev",
  "cloudflare_zone_id": "REPLACE_WITH_CLOUDFLARE_ZONE_ID",
  "lambda_url_hostname": "",
  "lambda_memory_size": 512,
  "lambda_timeout": 60,
  "log_retention_days": 30
}
```

`TF_SECRETS_JSON` for Lambda must contain the MCP auth token:

```json
{
  "mcp_auth_tokens": "REPLACE_WITH_MCP_AUTH_TOKEN"
}
```

After the first successful Lambda apply, get the hostname with
`terraform output -raw lambda_url_hostname`, add it to `TF_VARS_JSON` as
`lambda_url_hostname`, and run Apply again. Never put real secrets in the
`.tfvars.example` files or commit them to the repository.

The AWS role must trust this repository's GitHub OIDC identity and have access
to the S3 state bucket and DynamoDB lock table. Lambda also needs permissions
for ECR, Lambda, IAM role passing, CloudWatch Logs, ACM in `us-east-1`, and
CloudFront. Cloudflare DNS changes use `CLOUDFLARE_API_TOKEN`.

## Run locally

The following commands use AWS SSO and a local Docker Engine. The actual
`dev.tfvars` files are ignored by Git; the examples contain a placeholder for
the Cloudflare Zone ID and do not contain the MCP token.

Set the AWS and Cloudflare credentials in the current terminal session:

```bash
export AWS_PROFILE=sso
aws sso login --profile "$AWS_PROFILE"

read -rsp "Cloudflare API token: " CLOUDFLARE_API_TOKEN
printf '\n'
export CLOUDFLARE_API_TOKEN
```

The ECS dev stack currently owns the application DNS record. Apply its
configuration first to relinquish that record:

```bash
cd deployments/aws/lmr-ecs/dev
test -f dev.tfvars || cp dev.tfvars.example dev.tfvars
# Replace the Cloudflare Zone ID in dev.tfvars before continuing.
terraform init -backend-config=backend.hcl -input=false
terraform validate
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

Then prepare Lambda. The GHCR image is public, but Docker Engine and AWS CLI
must be available. For Docker Desktop, set `DOCKER_HOST` to the active context:

```bash
cd ../../lmr-lambda/dev
test -f dev.tfvars || cp dev.tfvars.example dev.tfvars
# Replace the Cloudflare Zone ID in dev.tfvars before continuing.

context=$(docker context show)
export DOCKER_HOST="$(docker context inspect "$context" --format '{{.Endpoints.docker.Host}}')"
docker info
```

Read the MCP token without echoing it or putting it in the shell history:

```bash
read -rsp "MCP auth token: " TF_VAR_mcp_auth_tokens
printf '\n'
export TF_VAR_mcp_auth_tokens
```

Initialize and deploy:

```bash
terraform init -backend-config=backend.hcl -input=false
terraform validate
```

If migrating state from the earlier Docker-provider setup, remove its old state
addresses once, after `terraform init` and only if they still appear in
`terraform state list`:

```bash
terraform state list
terraform state rm docker_image.advbox docker_tag.advbox docker_registry_image.advbox
```

Then plan and apply:

```bash
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

After the first successful Lambda apply, allow CloudFront's Function URL host:

```bash
export TF_VAR_lambda_url_hostname="$(terraform output -raw lambda_url_hostname)"
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

The `mcp_endpoint` output is the HTTPS MCP URL on the custom domain. The MCP
token is stored in Terraform state; protect the remote backend. Clear local
secret values when finished:

```bash
unset CLOUDFLARE_API_TOKEN TF_VAR_mcp_auth_tokens
```
