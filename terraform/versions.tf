terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # The bucket name contains the AWS account ID, so it lives in backend.hcl:
  #   terraform init -backend-config=backend.hcl
  backend "s3" {
    key     = "platform/terraform.tfstate"
    encrypt = true
    # Lock the state with a file in the bucket, so two runs can't change it at once.
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.name
      ManagedBy = "terraform"
    }
  }
}
