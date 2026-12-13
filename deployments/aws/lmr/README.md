# LMR Lambda deployment

This deployment runs the Advbox MCP container as an AWS Lambda image. A
CloudFront distribution provides HTTPS on `mcp.davidmrtns.dev`, with an ACM
certificate issued in `us-east-1`. CloudFront forwards requests to the Lambda
Function URL. The function URL itself remains directly reachable, so MCP
requests must still include the application token. The server validates Host
values exactly; after the first apply, add the generated Function URL hostname
to `lambda_url_hostname` and apply again.

The AWS resources are composed from reusable modules under `modules/aws`:
`lambda-function` manages the Lambda runtime and permissions, while
`lambda-cloudfront` manages the ACM certificate and HTTPS distribution. The
`moved` blocks in the dev stack preserve existing Terraform resource addresses
when the Lambda configuration is modularized.

## GitHub Actions

The workflows offer stack `lmr` and environment `dev`. Create a GitHub
Environment named `lmr-dev` and define:

- Variable `AWS_REGION` with `us-east-2`.
- Variable `TF_VARS_JSON` with the non-secret Terraform variables below.
- Secrets `AWS_TERRAFORM_ROLE_ARN` and `CLOUDFLARE_API_TOKEN`.
- Secret `TF_SECRETS_JSON` with sensitive Terraform variables.

Example `TF_VARS_JSON`:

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

Example `TF_SECRETS_JSON`:

```json
{
  "mcp_auth_tokens": "REPLACE_WITH_MCP_AUTH_TOKEN"
}
```

The workflow supplies `aws_region` from `AWS_REGION` and `environment` from the
selected input; do not include either in the JSON objects. After the first
successful Lambda apply, get the hostname with
`terraform output -raw lambda_url_hostname`, add it to `TF_VARS_JSON`, and run
Apply again.

The AWS role must trust this repository's GitHub OIDC identity and have access
to the S3 state bucket and DynamoDB lock table. Lambda also needs permissions
for ECR, Lambda, IAM role passing, CloudWatch Logs, ACM in `us-east-1`, and
CloudFront. Cloudflare DNS changes use `CLOUDFLARE_API_TOKEN`.

The remote backend remains at `lmr-lambda/dev/terraform.tfstate` in
`dev/backend.hcl`. This preserves the existing Lambda state and avoids
colliding with the previous ECS state key `lmr/dev/terraform.tfstate`; changing
the directory name does not migrate the state.

Terraform can store sensitive values in state, so keep the S3 backend
access-controlled. Plan artifacts are not uploaded because they can contain
secrets. The Apply workflow checks Docker availability because it copies the
GHCR image into ECR. GitHub-hosted Ubuntu runners include Docker and the AWS
CLI.

## Run locally

The commands below assume you start from the repository root. The local
`dev.tfvars` is ignored by Git; copy the example once and replace its Cloudflare
Zone ID. Do not put the MCP token in that file.

Set AWS SSO and provider credentials in the terminal session:

```bash
export AWS_PROFILE=sso
aws sso login --profile "$AWS_PROFILE"

read -rsp "Cloudflare API token: " CLOUDFLARE_API_TOKEN
printf '\n'
export CLOUDFLARE_API_TOKEN

read -rsp "MCP auth token: " TF_VAR_mcp_auth_tokens
printf '\n'
export TF_VAR_mcp_auth_tokens
```

Prepare Docker Desktop if that is the active Docker Engine:

```bash
context=$(docker context show)
export DOCKER_HOST="$(docker context inspect "$context" --format '{{.Endpoints.docker.Host}}')"
docker info
```

Initialize, validate, and apply:

```bash
cd deployments/aws/lmr/dev
test -f dev.tfvars || cp dev.tfvars.example dev.tfvars
# Replace the Cloudflare Zone ID in dev.tfvars before continuing.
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

After the first successful apply, allow CloudFront's Function URL host:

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
