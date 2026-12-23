terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    grafana = {
      source  = "grafana/grafana"
      version = "~> 4.0"
    }
  }

  # Estado remoto com lock nativo do S3 (sem DynamoDB).
  backend "s3" {
    bucket       = "tfstate-046989631992-us-east-2"
    key          = "sentinela/dev/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
