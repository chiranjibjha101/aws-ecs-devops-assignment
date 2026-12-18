# aws-ecs-devops-assignment

Containerized FastAPI service on AWS ECS Fargate behind an Application Load Balancer, backed by private RDS PostgreSQL, managed with modular Terraform and deployed through GitHub Actions with OIDC.

For design notes and the real issues hit along the way, see [docs/approach.md](docs/approach.md) and [docs/challenges.md](docs/challenges.md).

## Repo Layout

```text
app/                    FastAPI API (/ and /health), unit + integration tests, Dockerfile, Compose
terraform/bootstrap/    One-time setup: separate S3 state buckets, shared ECR, OIDC roles, CI alerts SNS
terraform/main/         Environment stack (network, security, rds, alb, ecs, observability)
  backend/              staging.hcl and prod.hcl for switching S3 remote state
  envs/                 staging.tfvars and prod.tfvars
.github/workflows/      pr.yml (PR checks) and deploy.yml (build, scan, staging, gated prod)
docs/                   approach.md and challenges.md
```

## 1. Running Locally

The API listens on `8080` and reads `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, and `DB_SSLMODE` (defaults to `require`).

```bash
# Start API + Postgres 16 (override APP_PORT if 8080 is already taken)
APP_PORT=18080 docker compose -f app/docker-compose.yml up -d --wait

curl http://127.0.0.1:18080/
curl http://127.0.0.1:18080/health

docker compose -f app/docker-compose.yml down -v
```

Running the unit tests inside a clean Python 3.13 container:

```bash
docker run --rm -v "$(pwd)/app:/app:ro" -w /app python:3.13-slim \
  sh -c "pip install --no-cache-dir -q -r requirements-dev.txt && pytest -v tests/test_unit.py"
```

## 2. Infrastructure Setup

You'll need Terraform `>= 1.10.0` (tested on `1.17.3`), AWS CLI v2 pointed at `ap-south-1`, and Docker.

### Bootstrap (run once)

`terraform/bootstrap/` keeps local state (`terraform/bootstrap/terraform.tfstate`, gitignored) because it creates the S3 state buckets that `terraform/main/` uses.

```bash
terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap plan
terraform -chdir=terraform/bootstrap apply
```

This provisions two seperate encrypted/versioned S3 state buckets (`ecs-staging-devops-tfstate-...` and `ecs-prod-devops-tfstate-...`), the shared `ecs-shared-devops-api` ECR repo, the GitHub OIDC provider + `staging`/`prod` deploy roles, and the `ecs-shared-devops-ci-alerts` SNS topic + notify role.

### Push initial image to ECR

Before applying `terraform/main/` the first time, push the `v0.1.0` image tag so ECS has an image to pull right away:

```bash
docker build -t ecs-devops-api:local ./app

aws ecr get-login-password --region ap-south-1 \
  | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com

docker tag ecs-devops-api:local <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com/ecs-shared-devops-api:v0.1.0
docker push <ACCOUNT_ID>.dkr.ecr.ap-south-1.amazonaws.com/ecs-shared-devops-api:v0.1.0
```

### Deploy Staging (and Production)

`terraform/main/` uses an empty `backend "s3" {}` block and switches state/config via `-backend-config` and `-var-file`:

```bash
# Staging
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/staging.hcl
terraform -chdir=terraform/main plan -var-file=envs/staging.tfvars
terraform -chdir=terraform/main apply -var-file=envs/staging.tfvars

ALB_DNS=$(terraform -chdir=terraform/main output -raw alb_dns_name)
curl -i "http://${ALB_DNS}/health"
```

To spin up prod with the exact same Terraform code (isolated VPC and isolated S3 state bucket):

```bash
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/prod.hcl
terraform -chdir=terraform/main apply -var-file=envs/prod.tfvars \
  -var="app_image_tag=<DEPLOYED_COMMIT_SHA>"
```

Both `.tfvars` files set `alert_email` for CloudWatch alarm emails. After applying, open your inbox and click Confirm subscription on the AWS SNS confirmation emails (one for CloudWatch alarms, one for CI alerts).

### GitHub Setup

- Keep the repo public if you are on GitHub Free, otherwise Environment approval gates won't work.
- Under Settings -> Environments, create `staging` and `production`, and add Required reviewers on `production`.
- No AWS access keys or SMTP passwords go in GitHub Secrets. Everything authenticates via OIDC (`id-token: write`), and CI failure emails go through `ecs-shared-devops-ci-alerts` using `ecs-shared-devops-ci-alerts-role`.

### Cleanup

Always destroy `terraform/main` before `terraform/bootstrap`:

```bash
terraform -chdir=terraform/main init -reconfigure -backend-config=backend/staging.hcl
terraform -chdir=terraform/main destroy -var-file=envs/staging.tfvars
```

## 3. Architecture Decisions

- ECS Fargate instead of EC2 or EKS keeps operations minimal for one API service, with task-level IAM and `awsvpc` networking.
- `terraform-aws-modules/vpc/aws` (`6.9.0`) handles the 2-AZ subnet and route table wiring (`public`, `private`, and isolated `database` subnets), and `cloudposse/label/null` (`0.25.0`) standardizes names and tags. Everything else (SGs, NACLs, RDS, ALB, ECS, IAM, CloudWatch) is written directly so nothing is hidden behind wrapper defaults.
- Remote state locking uses `use_lockfile = true` (S3 `.tflock` files) instead of DynamoDB, and staging/prod use seperated S3 buckets (`backend/staging.hcl` vs `backend/prod.hcl`).
- `aws_ecs_service` ignores changes to `task_definition` (`lifecycle { ignore_changes = [task_definition] }`) so Terraform runs don't roll back newer images deployed by CI/CD.
- `deploy.yml` builds once on merge to `main`, pushes `:${{ github.sha }}` to ECR, deploys staging, and then promotes that same immutable tag to production after approval.
- HTTPS (TLS 1.3 + HTTP 301 redirect) is ready behind `acm_certificate_arn` in `modules/alb/`, but since there's no custom domain attached, staging runs over HTTP on port `80`.
- Fargate doesn't have SSH or host syslog files, so system logging comes from VPC Flow Logs (`/vpc/...-flow-logs`), ECS EventBridge events (`/ecs/...-ecs-events`), and RDS logs, paired with API logs (`/ecs/...-api`) and ALB S3 access logs.

## 4. Security Considerations

- Only the ALB lives in public subnets. ECS tasks sit in private app subnets (`assign_public_ip = false`), and RDS sits in isolated data subnets (`publicly_accessible = false`, zero internet/NAT route).
- Security groups chain strictly: `0.0.0.0/0` -> ALB (`80`/`443`) -> ECS (`8080`) -> RDS (`5432`). The VPC default SG and default NACL are emptied out, and dedicated stateless NACLs enforce `1024-65535` return ports per tier.
- RDS forces TLS (`rds.force_ssl = 1`), and the container bundles AWS's `global-bundle.pem` CA and connects with `DB_SSLMODE=verify-full`.
- GitHub OIDC separates `staging` from `production` (prod role only trusts `:environment:production`) and isolates `ecs-shared-devops-ci-alerts-role` to `sns:Publish` only. Inside ECS, `ecs-exec` (ECR + Secrets Manager) is split from `ecs-task`.
- The `Dockerfile` runs as non-root `appuser`, strips `pip` and `ensurepip` from the final image, and Trivy scans both dependencies (`fs`) and containers (`CRITICAL,HIGH`) in CI.
- Regional WAFv2 (`enable_waf = true` in `prod.tfvars`) adds per-IP rate limiting (2000 req/5m) plus `AWSManagedRulesCommonRuleSet` and `AWSManagedRulesKnownBadInputsRuleSet`.

## 5. Cost Optimization

- Staging uses 1 Fargate task (`256` CPU / `512` MiB), `db.t3.micro` Single-AZ, a single shared NAT Gateway (`single_nat_gateway = true`), and keeps WAF disabled (`enable_waf = false`). Prod scales to `db.t3.small` Multi-AZ, 2 NAT Gateways, 2–6 tasks, and WAF enabled.
- A free S3 Gateway VPC endpoint routes ECR layer downloads directly to S3 instead of paying NAT Gateway data-processing charges.
- CloudWatch log groups expire after `14` days in staging (`30` in prod), ALB S3 access logs expire after `30` days, and ECR lifecycle rules expire untagged images after 7 days and keep at most 20 tagged images.

## 6. Secret Management & Backup Strategy

RDS manages its own master password via `manage_master_user_password = true`, keeping it in AWS Secrets Manager instead of `.tfvars`, git, or Terraform outputs. ECS injects `DB_USER` and `DB_PASSWORD` directly from the secret JSON (`<secret_arn>:username::` and `:password::`), readable only by `ecs-exec`.

Automated encrypted RDS snapshots run with `copy_tags_to_snapshot = true` (`1` day retention in staging, `7` days in prod). Prod enables `deletion_protection = true` and `skip_final_snapshot = false`; staging skips the final snapshot so teardown stays clean.

## 7. Monitoring & Logging

- Application logs: `/ecs/ecs-<env>-devops-api`
- System/network logs: `/ecs/ecs-<env>-devops-ecs-events` (EventBridge) and `/vpc/ecs-<env>-devops-flow-logs` (VPC Flow Logs), plus RDS `postgresql` and `upgrade` logs
- Access logs: ALB S3 access logs (`ecs-<env>-devops-alb-logs-...`)
- Two CloudWatch dashboards: `ecs-<env>-devops-app-alb` (request rate, 2xx/4xx/5xx, p50/p95/p99 latency, target health, ECS CPU/memory/ephemeral storage, app logs) and `ecs-<env>-devops-db-system` (RDS CPU, connections, memory, free storage, read/write latency & IOPS, ECS events, rejected VPC flow logs)
- 7 CloudWatch alarms (`alb_5xx`, `alb_high_latency`, `alb_unhealthy_hosts`, `ecs_high_cpu`, `ecs_high_memory`, `rds_high_cpu`, `rds_low_storage`) wired to SNS `ecs-<env>-devops-alerts`

## 8. Current Status & Next Steps

Staging is verified live end-to-end (bootstrap, VPC/NACLs/SGs, private RDS, ALB + ECS `/health` returning `200 ok`, CI/CD build/scan/staging deploy, and CloudWatch dashboards/alarms).

Still pending / optional:
1. Apply `terraform/bootstrap` and `terraform/main` staging to register the new SNS email subscriptions and confirm the two AWS SNS emails in `chiranjibjha1999@gmail.com`.
2. Apply `envs/prod.tfvars` if you want live prod infra to run `deploy-production` end-to-end.
3. Do a live RDS snapshot restore drill and trigger a test alarm/CI failure email.
4. Add a domain + ACM certificate (`acm_certificate_arn`) if enabling HTTPS on port `443`.
