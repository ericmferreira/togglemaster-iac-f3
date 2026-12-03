terraform {
  required_version = ">= 1.17.2"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.72.0"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "ToggleMaster-Fase3"
      Environment = "Persistent"
      ManagedBy   = "Terraform"
      Owner       = "DevOps"
    }
  }
}