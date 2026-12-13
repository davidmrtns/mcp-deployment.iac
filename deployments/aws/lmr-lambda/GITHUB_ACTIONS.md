# GitHub Actions: deployment configuration

The Terraform Plan and Apply workflows select a stack (`lmr-ecs` or
`lmr-lambda`) and environment (`dev`). Pull requests default to `lmr-ecs/dev`.
The selected GitHub Environment is named `<stack>-<environment>`, for example
`lmr-lambda-dev`.

Create a GitHub Environment for each stack/environment pair. Store the
following values in each environment:

| Type | Name | Purpose |
| --- | --- | --- |
| Variable | `AWS_REGION` | AWS provider and runner region for this deployment. |
| Variable | `TF_VARS_JSON` | JSON object containing this deployment's non-secret Terraform variables. |
| Secret | `AWS_TERRAFORM_ROLE_ARN` | Role assumed through GitHub OIDC by `aws-actions/configure-aws-credentials`. |
| Secret | `CLOUDFLARE_API_TOKEN` | Cloudflare provider authentication; grant DNS edit access to the configured zone. |
| Secret | `TF_SECRETS_JSON` | JSON object containing sensitive Terraform variables. |

`AWS_REGION` is also exposed to Terraform as `TF_VAR_aws_region`.
`TF_VAR_environment` comes from the workflow input. Do not include
`aws_region` or `environment` in either JSON object.

The JSON objects use Terraform variable names without the `TF_VAR_` prefix.
For example, the `lmr-lambda-dev` environment could contain:

`TF_VARS_JSON`:

```json
{
  "company_name": "lmr",
  "domain_name": "mcp.davidmrtns.dev",
  "cloudflare_zone_id": "<zone-id>",
  "lambda_url_hostname": "",
  "lambda_memory_size": 512,
  "lambda_timeout": 60,
  "log_retention_days": 30
}
```

`TF_SECRETS_JSON`:

```json
{
  "mcp_auth_tokens": "<token>"
}
```

For `lmr-ecs-dev`, put its stack-specific inputs in its own `TF_VARS_JSON`, for
example `company_name`, `vpc_cidr`, `zone_name`, `domain_name`,
`cloudflare_zone_id`, `manage_application_dns`, `repository_credentials_secret_arn`,
`enable_nat_gateway`, and `enable_execute_command`. Its `TF_SECRETS_JSON` can
be `{}` if it has no sensitive Terraform inputs.

For `lmr-lambda-dev`, `TF_VARS_JSON` must include `domain_name` and
`cloudflare_zone_id`, and `TF_SECRETS_JSON` must include `mcp_auth_tokens`.
Keep `lambda_url_hostname` empty for the first apply. After it completes, get
the hostname with `terraform output -raw lambda_url_hostname`, add it to
`TF_VARS_JSON`, and run Apply again so the function accepts requests forwarded
by CloudFront.

The workflow loads both JSON objects generically and exports their entries as
`TF_VAR_*` variables. Adding a new Terraform variable or deployment therefore
does not require changing the workflow's variable mappings; add it to that
deployment's GitHub Environment instead. The workflow choices themselves are
static and must be updated when adding a new stack or environment.

The AWS role must trust this repository's GitHub OIDC identity and have the
permissions required by the selected Terraform stack, including access to the
S3 state bucket and DynamoDB lock table. Lambda additionally needs permissions
for ECR, Lambda, IAM role passing, CloudWatch Logs, ACM in `us-east-1`, and
CloudFront. Cloudflare DNS changes use `CLOUDFLARE_API_TOKEN`.

Terraform can still store sensitive input values in its state. Keep the S3
backend encrypted and access-controlled. Plan artifacts are not uploaded,
because saved plans can contain sensitive values. The Apply workflow checks
Docker availability because Lambda copies the GHCR image into ECR.
GitHub-hosted Ubuntu runners include Docker and the AWS CLI.

## Local-only settings

- `AWS_PROFILE=sso` selects the local AWS SSO profile. GitHub Actions uses OIDC
  instead; do not create an `AWS_PROFILE` secret.
- `DOCKER_HOST` points the Docker CLI at the local Docker Desktop socket. It is
  usually unnecessary on GitHub-hosted runners.
- The backend bucket, state key, lock table, and backend region remain
  configured in each stack's `backend.hcl`.
