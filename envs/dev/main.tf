provider "aws" {
  region = "us-east-2"
  default_tags {
    tags = {
      project    = "sentinela"
      env        = "dev"
      managed_by = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}
