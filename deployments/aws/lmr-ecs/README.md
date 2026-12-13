# LMR ECS deployment

This directory contains the ECS deployment for LMR. Its dev configuration is
kept separate from Lambda at `dev/`; both stacks have independent Terraform
state. The dev stack currently relinquishes application DNS to the Lambda
deployment with `manage_application_dns = false`.

## GitHub Actions configuration

Create a GitHub Environment named `lmr-ecs-dev` with:

- Variable `AWS_REGION`, currently `us-east-2`.
- Variable `TF_VARS_JSON` containing the ECS Terraform variables as a JSON
  object.
- Secrets `AWS_TERRAFORM_ROLE_ARN` and `CLOUDFLARE_API_TOKEN`.
- Secret `TF_SECRETS_JSON`, set to `{}` when no sensitive Terraform inputs are
  needed.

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

Set `repository_credentials_secret_arn` to the ARN of an AWS Secrets Manager
secret if ECS needs credentials to pull a private GHCR image. The value is an
ARN, not the credential itself.

## Run locally

The local `dev.tfvars` file is ignored by Git. Copy the example once and replace
the Cloudflare Zone ID before applying.

Set AWS SSO and Cloudflare credentials in the current terminal session:

```bash
export AWS_PROFILE=sso
aws sso login --profile "$AWS_PROFILE"

read -rsp "Cloudflare API token: " CLOUDFLARE_API_TOKEN
printf '\n'
export CLOUDFLARE_API_TOKEN
```

Run Terraform from the ECS dev directory:

```bash
cd deployments/aws/lmr-ecs/dev
test -f dev.tfvars || cp dev.tfvars.example dev.tfvars
# Replace the Cloudflare Zone ID in dev.tfvars before continuing.
terraform init -backend-config=backend.hcl -input=false
terraform validate
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

Clear the Cloudflare token from the terminal session when finished:

```bash
unset CLOUDFLARE_API_TOKEN
```

The Lambda setup and its GitHub Actions configuration are documented in
[`../lmr-lambda/README.md`](../lmr-lambda/README.md).
