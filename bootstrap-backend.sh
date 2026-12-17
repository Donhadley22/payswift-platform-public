#!/usr/bin/env bash
set -euo pipefail

# Verify AWS credentials first
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION="${AWS_REGION:-eu-west-1}"
STATE_BUCKET="payswift-tf-state-${AWS_ACCOUNT_ID}"

echo "Bootstrapping S3-Native Terraform State Backend in ${REGION} for Account ${AWS_ACCOUNT_ID}..."

# 1. Create S3 Bucket if it does not already exist (idempotent)
if aws s3api head-bucket --bucket "$STATE_BUCKET" 2>/dev/null; then
  echo "✔ S3 Bucket '$STATE_BUCKET' already exists. Skipping creation."
else
  if [ "$REGION" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "$STATE_BUCKET" --region "$REGION"
  else
    aws s3api create-bucket \
      --bucket "$STATE_BUCKET" \
      --region "$REGION" \
      --create-bucket-configuration LocationConstraint="$REGION"
  fi
  echo "✔ Created S3 Bucket: $STATE_BUCKET"
fi

# 2. Enable Versioning (Required for state recovery & audit compliance)
aws s3api put-bucket-versioning \
  --bucket "$STATE_BUCKET" \
  --versioning-configuration Status=Enabled

# 3. Enable Server-Side Encryption (AES-256)
aws s3api put-bucket-encryption \
  --bucket "$STATE_BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# 4. Block All Public Access
aws s3api put-public-access-block \
  --bucket "$STATE_BUCKET" \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# 5. Generate terraform/backend.tf with S3-native locking (use_lockfile = true)
cat << TF_EOF > terraform/backend.tf
terraform {
  required_version = ">= 1.11.0"

  backend "s3" {
    bucket       = "${STATE_BUCKET}"
    key          = "prod/fintech-infra.tfstate"
    region       = "${REGION}"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.50" }
    helm   = { source = "hashicorp/helm", version = "~> 2.13" }
    random = { source = "hashicorp/random", version = "~> 3.6" }
  }
}
TF_EOF

# 6. Inject AWS Account ID into Kubernetes deployment manifests
sed -i "s/<AWS_ACCOUNT_ID>/${AWS_ACCOUNT_ID}/g" k8s/auth-deployment.yaml k8s/payment-deployment.yaml

echo "✅ Done! Backend configured with S3-native locking (use_lockfile = true)."
echo "Next: Update 'YOUR_GITHUB_ORG' in terraform/oidc-github.tf, then run 'cd terraform && terraform init && terraform apply'"
