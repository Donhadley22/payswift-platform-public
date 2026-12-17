# PaySwift Platform

[![React](https://img.shields.io/badge/React-18-087EA4?style=flat-square&logo=react&logoColor=white)](frontend/)
[![Node.js](https://img.shields.io/badge/Node.js-20-417E38?style=flat-square&logo=nodedotjs&logoColor=white)](services/)
[![Amazon EKS](https://img.shields.io/badge/AWS-Amazon_EKS-B45309?style=flat-square&logo=kubernetes&logoColor=white)](k8s/)
[![Terraform](https://img.shields.io/badge/Terraform-1.11%2B-623CE4?style=flat-square&logo=terraform&logoColor=white)](terraform/)
[![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-Deployments-2088FF?style=flat-square&logo=githubactions&logoColor=white)](.github/workflows/)

PaySwift is a fintech infrastructure demo with a React portal, two Express services, and AWS deployment configuration. The portal requests a sample login token and displays a mock NGN balance. The transfer endpoint returns a simulated receipt.

## Architecture

| Component | Role | Source |
| --- | --- | --- |
| React and Vite | Login and balance portal | [`frontend/`](frontend/) |
| Auth service | Sample login and health endpoint | [`services/auth-service/`](services/auth-service/) |
| Payment service | Mock balance, simulated transfer, and health endpoint | [`services/payment-service/`](services/payment-service/) |
| Kubernetes | Deployments, services, ingress, and a network policy | [`k8s/`](k8s/) |
| Terraform | AWS VPC, EKS, ECR, IAM, S3, and CloudFront | [`terraform/`](terraform/) |
| GitHub Actions | Frontend and backend deployment workflows | [`.github/workflows/`](.github/workflows/) |

## Run locally

Install Node.js and npm. The repository’s Dockerfiles and frontend workflow use Node.js 20. Run the following commands from the repository root in three separate terminals.

**Terminal 1 · Auth service**

```sh
cd services/auth-service
npm install
npm start
```

**Terminal 2 · Payment service**

```sh
cd services/payment-service
npm install
npm start
```

**Terminal 3 · Frontend**

```sh
cd frontend
npm install
npm run dev
```

Open the URL Vite prints, typically `http://localhost:5173`. The portal uses one API base URL and defaults to `http://localhost:8080`. For the buttons to work locally, run a reverse proxy on port `8080` with the following routes, or set `VITE_API_URL` in `frontend/.env.local` to an existing gateway that provides them. Preserve the full request path and restart Vite after changing the environment file.

| Path prefix | Local upstream |
| --- | --- |
| `/api/auth` | `http://localhost:8081` |
| `/api/payments` | `http://localhost:8082` |

You can verify both services directly without a gateway. On Windows PowerShell, use `curl.exe` if `curl` resolves to an alias.

```sh
curl http://localhost:8081/api/auth/health
curl http://localhost:8082/api/payments/health
```

## API reference

| Method | Path | Demo behavior |
| --- | --- | --- |
| `GET` | `/api/auth/health` | Returns auth service health. |
| `POST` | `/api/auth/login` | Accepts a JSON body with `email` and returns a fixed sample token and a mock KYC status. |
| `GET` | `/api/payments/health` | Returns payment service health. |
| `GET` | `/api/payments/balance` | Returns a fixed account balance in NGN. |
| `POST` | `/api/payments/transfer` | Echoes `amount` and `recipient` in a simulated receipt. |

The portal sends the sample token with the balance request. The payment service currently accepts requests without validating it. Use fixture data only.

## AWS deployment

This public snapshot uses placeholder AWS account IDs, a CloudFront hostname, and GitHub OIDC subject values. Replace them with your deployment settings before running the workflows.

The deployment configuration assumes `eu-west-1`, an EKS cluster named `payswift-eks`, and the `payswift-prod` Kubernetes namespace. Provisioning requires Bash, the AWS CLI with credentials for the target account, Terraform 1.11 or later, `kubectl`, and an existing GitHub OIDC provider in AWS.

1. Review [`bootstrap-backend.sh`](bootstrap-backend.sh) and [`terraform/backend.tf`](terraform/backend.tf). The bootstrap script creates or configures the versioned S3 state bucket and rewrites `terraform/backend.tf` for the current account. Review the registry URLs in [`k8s/`](k8s/) separately when deploying to another account.
2. Update the GitHub OIDC trust in [`terraform/oidc-github.tf`](terraform/oidc-github.tf) to match the deploying repository and branch or environment. Scope deployment permissions and grant the deploy role Kubernetes access before running the workflows.
3. After bootstrapping the state bucket, initialize Terraform and review the plan before applying it.

   ```sh
   terraform -chdir=terraform init
   terraform -chdir=terraform plan
   terraform -chdir=terraform apply
   ```

4. Configure the repository secrets used by the workflows.

   | Secret | Terraform output |
   | --- | --- |
   | `AWS_ROLE_ARN` | `github_actions_role_arn` |
   | `S3_FRONTEND_BUCKET` | `frontend_bucket_name` |
   | `CLOUDFRONT_DIST_ID` | `cloudfront_distribution_id` |

5. Once the deployment gaps below are addressed, run the [backend workflow](.github/workflows/backend-deploy.yml) followed by the [frontend workflow](.github/workflows/frontend-deploy.yml). Check both public health routes, then try login and balance in the portal.

### Deployment gaps

- **API routing.** The frontend workflow compiles in a fixed CloudFront URL. The Terraform distribution serves the S3 frontend. Configure an HTTPS route for `/api/*` to the backend and use that endpoint in the frontend build.
- **Load balancer probes.** The Ingress sets the auth health path for both services. Configure the payment Service to use `/api/payments/health`.
- **Image rollout.** Each backend matrix job applies both Deployments before setting its own image. Deploy both commit-SHA-tagged images together after the builds finish.
- **Deployment permissions.** The checked-in GitHub Actions role has `AdministratorAccess`. Replace it with permissions scoped to the deployment resources.

### Teardown

[`teardown.sh`](teardown.sh) deletes the Kubernetes namespace, frontend objects, container images, Terraform-managed resources, and the versioned state bucket. Verify the AWS account and Kubernetes context and back up any state you want to retain before using it.
