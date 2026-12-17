#!/usr/bin/env bash
set -euo pipefail

REGION="eu-west-1"
CLUSTER_NAME="payswift-eks"

echo "1. Updating kubeconfig and deleting Kubernetes Ingress & Namespace..."
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME" 2>/dev/null || true
kubectl delete ingress payswift-api-ingress -n payswift-prod --ignore-not-found
kubectl delete namespace payswift-prod --ignore-not-found

echo "Waiting 45 seconds for AWS Load Balancer Controller to remove the ALB..."
sleep 45

echo "2. Emptying Frontend S3 bucket..."
FRONTEND_BUCKET=$(terraform -chdir=terraform output -raw frontend_bucket_name 2>/dev/null || echo "")
if [ -n "$FRONTEND_BUCKET" ]; then
  aws s3 rm "s3://${FRONTEND_BUCKET}" --recursive || true
fi

echo "3. Deleting Docker images from ECR repositories..."
for repo in payswift/auth-service payswift/payment-service; do
  IMAGES=$(aws ecr list-images --repository-name "$repo" --region "$REGION" --query 'imageIds[*]' --output json 2>/dev/null || echo "[]")
  if [ "$IMAGES" != "[]" ] && [ -n "$IMAGES" ]; then
    aws ecr batch-delete-image --repository-name "$repo" --region "$REGION" --image-ids "$IMAGES" >/dev/null || true
  fi
done

echo "4. Destroying Terraform-managed infrastructure (VPC, EKS, CloudFront, ECR, IAM)..."
terraform -chdir=terraform destroy -auto-approve

echo "5. Deleting versioned Terraform S3 State Bucket..."
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
STATE_BUCKET="payswift-tf-state-${AWS_ACCOUNT_ID}"

if aws s3api head-bucket --bucket "$STATE_BUCKET" 2>/dev/null; then
  python3 - << PY
import subprocess, json

bucket = "${STATE_BUCKET}"
region = "${REGION}"

raw = subprocess.check_output(["aws", "s3api", "list-object-versions", "--bucket", bucket, "--output", "json"])
data = json.loads(raw)

objects = []
for v in data.get("Versions", []):
    objects.append({"Key": v["Key"], "VersionId": v["VersionId"]})
for m in data.get("DeleteMarkers", []):
    objects.append({"Key": m["Key"], "VersionId": m["VersionId"]})

if objects:
    subprocess.run([
        "aws", "s3api", "delete-objects",
        "--bucket", bucket,
        "--delete", json.dumps({"Objects": objects, "Quiet": True})
    ], check=True)
PY
  aws s3api delete-bucket --bucket "$STATE_BUCKET" --region "$REGION"
  echo "✔ Deleted Terraform State Bucket: $STATE_BUCKET"
fi

echo "✅ Teardown complete! Remember to Stop or Terminate your EC2 dev workstation in the AWS Console."
