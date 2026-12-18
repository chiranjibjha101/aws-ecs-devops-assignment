# Approach & Architecture Notes

This project runs a small Python FastAPI service on AWS ECS Fargate behind an Application Load Balancer, talking to a private RDS PostgreSQL database. Terraform handles all the AWS setup and GitHub Actions takes care of tests, scanning, and deployments.

I wanted the setup to stay modular and easy to debug across staging and production without dragging in heavy wrapper modules for everything. Basically, use a community module where AWS wiring is tedious (VPC/subnets), and write the rest directly so I know every resource and IAM permission in there.

## Splitting Bootstrap and Main Terraform

There are two separate Terraform directories:

`terraform/bootstrap/` runs once with local state (`terraform.tfstate`, ignored in `.gitignore`). It creates the pieces that have to exist before the main stack or CI can run:
- Separate S3 state buckets for staging and prod (`ecs-staging-devops-tfstate-...` and `ecs-prod-devops-tfstate-...`), with versioning, AES256 encryption, public access blocks, and a TLS-only bucket policy.
- One shared ECR repo (`ecs-shared-devops-api`) with immutable tags, scan-on-push, and a lifecycle rule to clean up old images.
- The GitHub Actions OIDC provider and IAM roles (`staging` and `prod`), generated with `for_each` from `locals.tf`.
- A shared CI failure SNS topic (`ecs-shared-devops-ci-alerts`) subscribed to email, plus a small `ecs-shared-devops-ci-alerts-role` role that only has `sns:Publish`.

`terraform/main/` holds the environment infrastructure. It leaves `backend "s3" {}` empty in `versions.tf` and selects the right state bucket at init time using `-backend-config=backend/staging.hcl` or `backend/prod.hcl`, paired with `envs/staging.tfvars` or `envs/prod.tfvars`. Since Terraform is on `>= 1.10.0` (tested on `1.17.3`), both backends use `use_lockfile = true` for native S3 `.tflock` locking instead of spinning up a DynamoDB table.

Inside `terraform/main/`, things are split into 6 local modules:

1. `modules/network/` wraps `terraform-aws-modules/vpc/aws` (`6.9.0`). It sets up 2 AZs with public, private (app), and database (data) subnets. Data subnets have their own route table with no internet gateway or NAT route at all. It also attaches a free S3 Gateway VPC endpoint to the private route tables so ECR image pulls stay off the NAT Gateway.
2. `modules/security/` defines our own security groups (`alb`, `app`, `rds`) using standalone `aws_vpc_security_group_ingress_rule` and `egress_rule` resources, plus custom stateless NACLs (`public`, `app`, `data`) with explicit `1024-65535` return rules. The VPC module's default SG and default NACL are both wiped empty so nothing slips through open defaults.
3. `modules/rds/` creates `aws_db_instance` (`postgres` `17.12`) and an `aws_db_parameter_group`. Setting `manage_master_user_password = true` lets RDS create and rotate the password in Secrets Manager, keeping credentials out of `.tfvars` and state outputs. The parameter group sets `rds.force_ssl = 1` and exports `postgresql` and `upgrade` logs to CloudWatch.
4. `modules/alb/` creates the public ALB (`drop_invalid_header_fields = true`), an IP-mode target group on port `8080` checking `GET /health`, and an S3 bucket for ALB access logs with 30-day expiration. It also supports optional HTTPS (`acm_certificate_arn`) and WAFv2 (`enable_waf`), both left off in staging to keep costs down.
5. `modules/ecs/` sets up the Fargate cluster (Container Insights on), separate `ecs-exec` and `ecs-task` IAM roles, task definition, ECS service, and CPU/memory target-tracking autoscaling (`autoscaling.tf`). The service enables circuit-breaker rollback and uses `lifecycle { ignore_changes = [task_definition] }` so running `terraform apply` later won't undo image updates pushed by GitHub Actions.
6. `modules/observability/` handles VPC Flow Logs, an EventBridge rule sending ECS task/service state changes to CloudWatch Logs, 7 CloudWatch metric alarms wired to an SNS topic (`ecs-<env>-devops-alerts`), and two dashboards (`app-alb` and `db-system`).

For naming and tags, `cloudposse/label/null` (`0.25.0`) is chained down through `context` into each module, and `locals.tf` maps with `for_each` drive repeated resources (S3 buckets, OIDC roles, SGs/rules, NACL rules, alarms, dashboards) so we aren't copy-pasting blocks.

## App and Container Setup

The API in `app/` is a lightweight FastAPI service on port `8080`. `GET /` returns the service name, environment, and `GIT_SHA`, and `GET /health` runs `SELECT 1` against Postgres (returning `200` if healthy or `503` if the DB is down).

Rather than building a single `DATABASE_URL` string, `app/src/config.py` reads `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and `DB_SSLMODE`. That lets ECS pull `username` and `password` straight out of the RDS Secrets Manager JSON (`:username::` and `:password::`) without extra startup scripts.

The `Dockerfile` uses a multi-stage `python:3.13-slim` build, runs as non-root `appuser`, downloads AWS's `global-bundle.pem` into `/etc/ssl/certs/rds-global-bundle.pem` for `DB_SSLMODE=verify-full`, and removes `pip` and `ensurepip` from the runtime layer.

## CI/CD and Promotion Flow

Both workflows in `.github/workflows/` authenticate to AWS over OIDC (`permissions: id-token: write`) instead of static access keys.

`pr.yml` runs on pull requests to `main`: unit tests, integration tests against a `postgres:16-alpine` service container, Trivy `fs` dependency scan, Docker build + Trivy `image` scan (`CRITICAL,HIGH`), and `terraform fmt -check` + `validate`.

`deploy.yml` runs on pushes to `main`. It re-runs the tests and Trivy `fs` scan, builds and Trivy-scans the image tagged with `${{ github.sha }}`, pushes it to ECR, and updates staging (`ecs-staging-devops-api`). After staging stabilizes, `deploy-production` pauses at GitHub's `production` environment approval gate. Once approved, it assumes `ecs-prod-devops-github-deploy` (whose IAM trust policy strictly requires `:environment:production`) and deploys the exact same image SHA without rebuilding.

If either workflow fails, `notify-failure` assumes `ecs-shared-devops-ci-alerts-role` (only allowed to call `sns:Publish`) and sends an email alert through `ecs-shared-devops-ci-alerts`.
