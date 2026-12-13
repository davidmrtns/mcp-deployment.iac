bucket         = "lmr-mcp-terraform-state-new"
key            = "lmr-lambda/dev/terraform.tfstate"
region         = "us-east-2"
dynamodb_table = "lmr-mcp-terraform-lock-new"
encrypt        = true
