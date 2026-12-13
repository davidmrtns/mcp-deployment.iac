# GitHub Actions: LMR Lambda

The Terraform Plan and Apply workflows select stack `lmr` and environment
`dev`. The selected GitHub Environment is `lmr-dev`.

Configure these values in GitHub **Settings → Environments → lmr-dev**:

| Type | Name | Value |
| --- | --- | --- |
| Variable | `AWS_REGION` | `us-east-2` |
| Variable | `TF_VARS_JSON` | JSON object with non-secret Terraform inputs |
| Secret | `AWS_TERRAFORM_ROLE_ARN` | AWS role ARN trusted for this repository's GitHub OIDC identity |
| Secret | `CLOUDFLARE_API_TOKEN` | Token with DNS edit permission for the domain's zone |
| Secret | `TF_SECRETS_JSON` | JSON object with sensitive Terraform inputs |

For example:

`TF_VARS_JSON`:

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

`TF_SECRETS_JSON`:

```json
{
  "mcp_auth_tokens": "REPLACE_WITH_MCP_AUTH_TOKEN"
}
```

Use Terraform variable names without the `TF_VAR_` prefix. The workflow supplies
`aws_region` from `AWS_REGION` and `environment` from the selected input; do
not include either in the JSON objects. After the first successful apply, get
the Function URL hostname with `terraform output -raw lambda_url_hostname`,
add it to `TF_VARS_JSON`, and run Apply again.

The AWS role needs permissions for the S3 state bucket, DynamoDB lock table,
ECR, Lambda, IAM role passing, CloudWatch Logs, ACM in `us-east-1`, and
CloudFront. The Lambda apply runs `docker info` and copies the public GHCR
image into ECR. GitHub-hosted Ubuntu runners include Docker and the AWS CLI.

The plan workflow does not upload plan artifacts because they can contain
sensitive values. Terraform state can also contain `mcp_auth_tokens`; keep
the S3 backend encrypted and access-controlled.
