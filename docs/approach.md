# Approach & Architecture Notes

This repo sets up a small containerized Python API on AWS ECS Fargate backed by a private RDS PostgreSQL database, with Terraform managing the infrastructure and GitHub Actions handling CI/CD.

The main idea from the start was to keep things modular and repeatable across staging and production without overcomplicating stuff I'd have to debug later. So instead of throwing everything into one giant `main.tf` or pulling in third-party wrapper modules for every single resource, I split it up based on what actually needs custom logic vs routine boilerplate.

## 1. How the Terraform is split

There are two separate Terraform roots:

- `terraform/bootstrap/` — applied once using local state (`terraform.tfstate`, ignored by git). It creates the things `terraform/main/` and CI/CD depend on before anything else can exist:
  - Two seperate S3 buckets for remote state (`ecs-staging-devops-tfstate-...` and `ecs-prod-devops-tfstate-...`), both encrypted, versioned, public-access blocked, and locked down to TLS-only requests.
  - One shared ECR repo (`ecs-shared-devops-api`) with immutable image tags, scan-on-push, and a lifecycle cleanup policy.
  - The GitHub Actions OIDC identity provider and two IAM deploy roles (`staging` and `prod`) generated with a `for_each` loop in `locals.tf`.
- `terraform/main/` — the actual environment stack. It uses an empty `backend "s3" {}` block and switches environments at init time using `.hcl` backend config files (`backend/staging.hcl` and `backend/prod.hcl`) plus `.tfvars` files (`envs/staging.tfvars` and `envs/prod.tfvars`). Both state backends use `use_lockfile = true` (introduced in Terraform 1.10+) so locking happens natively in S3 via `.tflock` files without needing a DynamoDB table.

Inside `terraform/main/`, the code is broken into 6 focused modules:

1. `modules/network/` — wraps `terraform-aws-modules/vpc/aws` (`6.9.0`). VPC wiring has a lot of repetitive subnet/route-table plumbing so the registry module makes sense here. It creates 2 AZs with public, private (app), and isolated database (data) subnets. Database subnets have no internet gateway or NAT route at all. It also attaches a free S3 Gateway VPC endpoint to the private route tables so ECR image pulls don't burn NAT Gateway data charges.
2. `modules/security/` — written directly instead of using defaults from the VPC module. By default the VPC module leaves the default NACL open, so I locked down the default SG and default NACL with empty rules and created explicit security groups (`alb`, `app`, `rds`) using `aws_vpc_security_group_ingress_rule`/`egress_rule` plus dedicated stateless NACLs (`public`, `app`, `data`) with explicit ephemeral return ports (`1024-65535`).
3. `modules/rds/` — direct `aws_db_instance` (`postgres` `17.12`) and `aws_db_parameter_group`. Uses `manage_master_user_password = true` so AWS generates and rotates the password in Secrets Manager (nothing sensitive touches Terraform state or tfvars). Enforces TLS with `rds.force_ssl = 1` and exports `postgresql` and `upgrade` logs to CloudWatch.
4. `modules/alb/` — public ALB (`drop_invalid_header_fields = true`), target group with `target_type = "ip"` on port `8080` checking `GET /health`, and an S3 bucket for ALB access logs with a 30-day expiry. Also supports optional `acm_certificate_arn` (HTTPS + 301 redirect) and `enable_waf` (WAFv2 with rate limiting and AWS managed rules), kept off in staging to save cost.
5. `modules/ecs/` — ECS Fargate cluster with Container Insights, separate `ecs-exec` and `ecs-task` IAM roles, task definition, service, and CPU/memory target-tracking autoscaling (`modules/ecs/autoscaling.tf`). The service has `deployment_circuit_breaker` enabled with rollback, and `lifecycle { ignore_changes = [task_definition] }` so running `terraform apply` later doesn't accidentally revert a newer image deployed by GitHub Actions.
6. `modules/observability/` — VPC Flow Logs, EventBridge rule forwarding ECS task/service state changes to CloudWatch Logs, an SNS alerts topic, 7 CloudWatch metric alarms (ALB 5xx, p95 latency, unhealthy targets, ECS CPU/memory, RDS CPU and low storage), and two CloudWatch dashboards (`app-alb` and `db-system`).

For naming and tagging everywhere, I chained `cloudposse/label/null` (`0.25.0`) via `context` so every resource gets consistent names and `Namespace`/`Environment`/`Name` tags, and used `locals.tf` maps with `for_each` wherever multiple similar resources are created (S3 buckets, OIDC roles, SGs/rules, NACL rules, alarms, dashboards).

## 2. Application & Container choices

The API in `app/` is a small FastAPI service listening on `8080` with `GET /` (returns service name, environment, and `GIT_SHA`) and `GET /health` (runs `SELECT 1` against Postgres and returns `200` or `503`).

- Rather than baking a single `DATABASE_URL`, the app reads `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and `DB_SSLMODE` (defaulting to `require`, set to `verify-full` in ECS). That lets ECS pull `username` and `password` directly from the RDS Secrets Manager JSON (`<secret_arn>:username::` and `:password::`) without extra glue code.
- The `Dockerfile` is a multi-stage `python:3.13-slim` build running as a non-root user (`appuser`), with AWS's `global-bundle.pem` downloaded into `/etc/ssl/certs/rds-global-bundle.pem` for `verify-full` TLS validation, and `pip`/`ensurepip` removed from the final runtime layer.

## 3. CI/CD Promotion Model

Instead of storing long-lived AWS keys in GitHub Secrets, both `.github/workflows/pr.yml` and `deploy.yml` use GitHub OIDC (`permissions: id-token: write`).

- **On PRs (`pr.yml`):** runs unit tests + real `postgres:16-alpine` integration tests, Trivy `fs` dependency scan + Trivy `image` scan (`CRITICAL,HIGH`), and `terraform fmt -check` + `validate`.
- **On merge to `main` (`deploy.yml`):** re-runs tests and Trivy `fs`, builds the container tagged with the exact commit SHA (`${{ github.sha }}`), scans the built image with Trivy, pushes to the shared ECR repo, deploys to staging, and then pauses at GitHub's `production` environment approval gate.
- Once approved, `deploy-production` assumes `ecs-prod-devops-github-deploy` (whose IAM trust policy strictly requires `:environment:production` in the OIDC `sub` claim) and deploys the exact same image URI from ECR—never rebuilding between staging and prod.
- Failures in either workflow trigger a `notify-failure` job that assumes the dedicated `ecs-shared-devops-ci-alerts-role` (which only has `sns:Publish` permission) and sends an email alert via the bootstrap SNS topic (`ecs-shared-devops-ci-alerts`).
