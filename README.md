# aws-ecs-devops-assignment

End-to-end AWS deployment for a containerized FastAPI service running on ECS Fargate behind an Application Load Balancer, backed by a private RDS PostgreSQL database, provisioned with modular Terraform and deployed via GitHub Actions + OIDC.

If you want the deeper design reasoning or the real snags we ran into while building this, check [docs/approach.md](docs/approach.md) and [docs/challenges.md](docs/challenges.md).

## Repo Layout

```text
app/                    FastAPI service (/ and /health), unit + integration tests, Dockerfile, Compose
terraform/bootstrap/    One-time setup: separate S3 state buckets, shared ECR repo, GitHub OIDC roles
terraform/main/         Environment stack (modules: network, security, rds, alb, ecs, observability)
  backend/              staging.hcl and prod.hcl for switching S3 remote state
  envs/                 staging.tfvars and prod.tfvars
.github/workflows/      pr.yml (PR checks) and deploy.yml (build, scan, staging, gated prod)
docs/                   approach.md and challenges.md
```

---

## 1. Running the App Locally

The API listens on port `8080` and expects PostgreSQL (`DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, plus `DB_SSLMODE`, which defaults to `require`).

```bash
# Run API + Postgres 16 locally (override APP_PORT if 8080 is busy on your machine)
APP_PORT=18080 docker compose -f app/docker-compose.yml up -d --wait

curl http://127.0.0.1:18080/
curl http://127.0.0.1:18080/health

docker compose -f app/docker-compose.yml down -v
```

To run the unit tests in a clean Python 3.13 container:

```bash
docker run --rm -v "$(pwd)/app:/app:ro" -w /app python:3.13-slim \
  sh -c "pip install --no-cache-dir -q -r requirements-dev.txt && pytest -v tests/test_unit.py"
```

---

## 2. Setting Up and Running the Infrastructure

Prerequisites: Terraform `>= 1.10.0` (tested on `1.17.3`), AWS CLI v2 configured for `ap-south-1`, and Docker.

### Step A: Bootstrap (run once)

`terraform/bootstrap/` uses local state (`terraform/bootstrap/terraform.tfstate`, gitignored) because it creates the S3 state buckets that `terraform/main/` needs.

```bash
terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap plan
terraform -chdir=terraform/bootstrap apply
```

This creates:
- Two seperate encrypted, versioned S3 state buckets (`ecs-staging-devops-tfstate-...` and `ecs-prod-devops-tfstate-...`)
- Shared ECR repository (`ecs-shared-devops-api`) with immutable tags and scan-on-push
- GitHub Actions OIDC provider + `ecs-staging-devops-github-deploy` and `ecs-prod-devops-github-deploy` IAM roles

### Step B: Push the initial image to ECR

ECS needs an existing image tag (`v0.1.0` by default) on the very first apply so the task starts healthy right away:

```bash
docker build -t ecs-devops-api:local ./app

aws ecr get-login-password --region ap-south-1 \
  | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com

docker tag ecs-devops-api:local <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com/ecs-shared-devops-api:v0.1.0
docker push <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com/ecs-shared-devops-api:v0.1.0
```

### Step C: Provision Staging (and Production when ready)

`terraform/main/` keeps an empty `backend "s3" {}` block and selects the enviroment via `-backend-config` and `-var-file`:

```bash
# Staging
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/staging.hcl
terraform -chdir=terraform/main plan -var-file=envs/staging.tfvars
terraform -chdir=terraform/main apply -var-file=envs/staging.tfvars

# Check live ALB /health
ALB_DNS=$(terraform -chdir=terraform/main output -raw alb_dns_name)
curl -i "http://${ALB_DNS}/health"
```

To switch to **prod** (same Terraform code, isolated VPC and isolated S3 state bucket):

```bash
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/prod.hcl
terraform -chdir=terraform/main apply -var-file=envs/prod.tfvars \
  -var="app_image_tag=<DEPLOYED_COMMIT_SHA>"
```

Both `staging.tfvars` and `prod.tfvars` configure `alert_email` for CloudWatch alarm SNS email notifications (remember to click the AWS SNS confirmation link sent to your inbox after applying).

### Step D: GitHub Repository Setup for CI/CD

1. Make sure the repository is **public** if you're on GitHub Free (required for Environment approval gates).
2. Under **Settings -> Environments**, create `staging` and `production`, and add **Required reviewers** on `production`.
3. Failure emails from `notify-failure` in `pr.yml` and `deploy.yml` publish to the bootstrap SNS topic (`ecs-shared-devops-ci-alerts`) via OIDC using the `ecs-shared-devops-ci-alerts-role` (scoped only to `sns:Publish`).
4. No AWS access keys or SMTP passwords are needed—GitHub Actions authenticates via OIDC (`id-token: write`).

### Tearing Down

Always destroy `terraform/main` before `terraform/bootstrap`:

```bash
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/staging.hcl
terraform -chdir=terraform/main destroy -var-file=envs/staging.tfvars
```

---

## 3. Architecture Decisions

- **ECS Fargate over EC2/EKS:** No worker nodes or OS patching to maintain for a single API service, and task-level IAM + `awsvpc` networking keep things clean.
- **VPC module + custom everything else:** Used `terraform-aws-modules/vpc/aws` (`6.9.0`) for the 3-tier subnet/route-table wiring across 2 AZs (`public`, `private`/app, `database`/data), and `cloudposse/label/null` (`0.25.0`) for consistent naming/tagging. Security groups, NACLs, RDS, ALB, ECS, IAM, and CloudWatch resources are written directly so nothing is hidden behind opaque wrapper defaults.
- **S3 native locking (`use_lockfile = true`):** Uses Terraform 1.10+'s `.tflock` file directly in S3 instead of maintaining a DynamoDB lock table.
- **Separate state buckets per environment:** Staging and prod use dedicated S3 state buckets (`backend/staging.hcl` and `backend/prod.hcl`) rather than sharing one bucket, keeping blast radius seperated.
- **Terraform ignores ECS `task_definition`:** `aws_ecs_service` has `lifecycle { ignore_changes = [task_definition] }` so running `terraform apply` for infra changes won't roll back a newer image version deployed by GitHub Actions.
- **Promote the exact image SHA:** `deploy.yml` builds once on merge to `main`, tags with `${{ github.sha }}`, deploys to staging, and then promotes that same immutable ECR image to production after manual approval.
- **HTTP without a domain:** HTTPS is implemented behind `acm_certificate_arn` in `modules/alb/` (TLS 1.3 listener + HTTP 301 redirect), but because there is no custom domain/Route 53 zone attached yet, staging runs on HTTP port `80`.
- **Fargate system logging:** Fargate tasks have no SSH or host `/var/log` syslog, so system-level visibility comes from **VPC Flow Logs** (`/vpc/...-flow-logs`), **ECS Task/Service EventBridge events** (`/ecs/...-ecs-events`), and **RDS PostgreSQL logs**, alongside app logs (`/ecs/...-api`) and ALB S3 access logs.

---

## 4. Security Considerations

- **Network isolation:** Only the ALB sits in public subnets. ECS tasks run in private app subnets (`assign_public_ip = false`) and RDS sits in isolated data subnets with `publicly_accessible = false` and no internet/NAT route.
- **Defense in depth (SGs + NACLs):** Security groups follow strict chaining (`0.0.0.0/0` -> ALB `80/443` -> ECS `8080` -> RDS `5432`). The VPC default SG and default NACL are emptied out, and explicit stateless NACLs enforce `1024-65535` ephemeral return rules per tier.
- **TLS everywhere on the data path:** RDS enforces `rds.force_ssl = 1`, and the container bakes in AWS's `global-bundle.pem` CA and connects with `DB_SSLMODE=verify-full`.
- **Least-privilege IAM & OIDC:** GitHub OIDC separates `staging` from `production` (prod role only accepts `:environment:production`). ECS separates the `ecs-exec` role (pulling ECR + reading the DB secret) from the `ecs-task` runtime role.
- **Supply-chain & container hardening:** Multi-stage `Dockerfile` runs as non-root `appuser`, strips `pip` and `ensurepip` from the final image, and Trivy scans both dependencies (`fs`) and the built image (`CRITICAL,HIGH`) in CI before anything reaches ECR.
- **WAFv2 (prod):** `enable_waf = true` in `prod.tfvars` attaches a regional WAFv2 Web ACL with per-IP rate limiting (2000 req/5m) and `AWSManagedRulesCommonRuleSet` + `AWSManagedRulesKnownBadInputsRuleSet`.

---

## 5. Cost Optimization Measures

- **Right-sized staging vs prod:** Staging runs 1 Fargate task (`256` CPU / `512` MiB), `db.t3.micro` Single-AZ, 1 shared NAT Gateway (`single_nat_gateway = true`), and keeps WAF disabled (`enable_waf = false`). Prod scales up to `db.t3.small` Multi-AZ, 2 tasks with `2–6` autoscaling, 1 NAT Gateway per AZ, and WAF enabled.
- **Free S3 Gateway VPC endpoint:** Keeps private-subnet S3/ECR layer downloads off the NAT Gateway, avoiding per-GB NAT processing fees at zero hourly endpoint cost.
- **Log retention & expiry:** CloudWatch log groups expire after `14` days in staging (`30` in prod), ALB S3 access logs expire after `30` days, and ECR lifecycle rules prune untagged images after 7 days and cap tagged images at 20.

---

## 6. Secret Management & Backup Strategy

### Secret Management
- RDS creates and manages its own master password via `manage_master_user_password = true`, storing it in AWS Secrets Manager (`master_user_secret`). No database passwords live in `.tfvars`, git, GitHub Secrets, or Terraform state outputs.
- ECS injects `DB_USER` and `DB_PASSWORD` at task startup using Secrets Manager JSON key references (`<secret_arn>:username::` and `:password::`), granted strictly to the `ecs-exec` role for that specific secret ARN.

### Backup Strategy
- Automated RDS snapshots are enabled with `storage_encrypted = true` and `copy_tags_to_snapshot = true` (`1` day retention in staging, `7` days in prod).
- Prod sets `deletion_protection = true` and `skip_final_snapshot = false` (creating a final snapshot on destroy), while staging allows quick teardown (`skip_final_snapshot = true`).

---

## 7. Monitoring & Logging

- **Centralized logs:**
  - Application: `/ecs/ecs-<env>-devops-api`
  - System/Network: `/ecs/ecs-<env>-devops-ecs-events` (EventBridge) and `/vpc/ecs-<env>-devops-flow-logs` (VPC Flow Logs), plus RDS `postgresql` and `upgrade` logs
  - Access: ALB S3 access logs (`ecs-<env>-devops-alb-logs-...`)
- **Two CloudWatch dashboards:**
  1. `ecs-<env>-devops-app-alb` — request rate, 2xx/4xx/5xx counts, p50/p95/p99 latency, healthy/unhealthy targets, ECS CPU/memory/ephemeral storage, and recent app logs.
  2. `ecs-<env>-devops-db-system` — RDS CPU, connections, freeable memory, free storage, read/write latency & IOPS, ECS task state events, and rejected VPC flow log summary.
- **Alarms:** 7 CloudWatch alarms (`alb_5xx`, `alb_high_latency`, `alb_unhealthy_hosts`, `ecs_high_cpu`, `ecs_high_memory`, `rds_high_cpu`, `rds_low_storage`) wired to SNS `ecs-<env>-devops-alerts`.

---

## 8. Current Status & Next Steps

What is already verified live on staging: bootstrap (S3 state buckets, ECR, OIDC), VPC/subnets/NACLs/SGs, private RDS (`db.t3.micro`), ALB + ECS Fargate (`GET /health` returning `200 ok`), CI/CD up through staging deploy (`deploy.yml` pushing to ECR and updating staging), and the observability stack (`modules/observability/`).

Pending / optional next steps:
1. Apply `envs/prod.tfvars` if you want to spin up the production environment and run the gated `deploy-production` job end-to-end.
2. Run a live RDS snapshot / point-in-time restore drill in staging and verify CloudWatch + CI SNS email delivery after confirming the SNS subscription emails.
3. Attach a custom domain + ACM certificate (`acm_certificate_arn`) to enable HTTPS (`443`) on the ALB.
