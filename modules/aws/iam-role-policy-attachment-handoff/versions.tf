terraform {
  // OpenTofu or Terraform 1.10 or later: the removed block needs lifecycle { destroy = false }, which
  // OpenTofu accepts from 1.10.
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
