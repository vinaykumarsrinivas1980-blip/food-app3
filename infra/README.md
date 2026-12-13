# Infrastructure as Code (`infra/`)

This directory contains declarative infrastructure and Kubernetes deployment manifests for **ARTI Health**:

## 1. Terraform (`infra/terraform/`)

Provisions Google Cloud Run v2 services (`arti-health-backend`, `arti-health-web`), Secret Manager secrets (`ROBOFLOW_API_KEY`, `GEMINI_API_KEY`), and a least-privilege runtime service account.

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

## 2. Helm Chart (`infra/helm/arti-health/`)

Deploys the Flutter Web frontend and Node.js Express backend to Kubernetes with:
- Non-root pod and container `securityContext` (`allowPrivilegeEscalation: false`, dropped capabilities, `readOnlyRootFilesystem: true` on backend with bounded `emptyDir` upload volume)
- HTTP liveness and readiness probes on `/health` and `/`
- `HorizontalPodAutoscaler` (`autoscaling/v2`)
- `NetworkPolicy` isolating backend ingress to the web proxy and egress to DNS + HTTPS (`443`)

```bash
helm upgrade --install arti-health ./infra/helm/arti-health \
  --namespace arti-health --create-namespace
```
