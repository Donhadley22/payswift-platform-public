terraform {
  required_version = ">= 1.11.0"

  backend "s3" {
    bucket       = "payswift-tf-state-000000000000"
    key          = "prod/fintech-infra.tfstate"
    region       = "eu-west-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.50" }
    helm   = { source = "hashicorp/helm", version = "~> 2.13" }
    random = { source = "hashicorp/random", version = "~> 3.6" }
  }
}
