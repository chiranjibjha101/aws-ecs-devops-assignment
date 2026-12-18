# Challenges & Resolutions

Here are the actual issues that came up while building and testing this setup, along with how each one was sorted out.

## 1. Host port 8080 already allocated during local Compose testing

- **What happened:** When bringing up `app/docker-compose.yml` locally to verify `GET /health` against Postgres, Docker failed with `Bind for 0.0.0.0:8080 failed: port is already allocated` because another service on the machine was already listening on `8080`.
- **Fix:** Changed the host mapping in `app/docker-compose.yml` from `"8080:8080"` to `"${APP_PORT:-8080}:8080"`. That keeps `8080` as the default while letting anyone override it cleanly (tested locally with `APP_PORT=18080`).

## 2. RDS `db.t4g.micro` AZ capacity error in `ap-south-1`

- **What happened:** During the first `terraform apply` for staging RDS (`postgres 17.12` on `gp3`), AWS rejected `CreateDBInstance` with:
  `InvalidVPCNetworkStateFault: You can't create a db.t4g.micro database instance because no subnets exist in Availability Zones with sufficient capacity for VPC and storage type : gp3 for db.t4g.micro. Please first create at least one new subnet; choose from these Availability Zones: ap-south-1c.`
  Our VPC had grabbed the first two AZs (`ap-south-1a` and `ap-south-1b`) via `slice(data.aws_availability_zones.available.names, 0, 2)`.
- **Investigation:** Checked `aws rds describe-orderable-db-instance-options` for `postgres 17.12` + `gp3` in `ap-south-1`. `db.t4g.micro` was only listed in `ap-south-1b` and `ap-south-1c` (with `1b` out of capacity), and `db.t4g.small` was only in `ap-south-1c`. Meanwhile, `db.t3.micro` and `db.t3.small` were available across all three AZs (`1a`, `1b`, `1c`).
- **Fix:** Switched `staging.tfvars` to `db.t3.micro` and `prod.tfvars` to `db.t3.small` instead of changing VPC AZs, which avoided tearing down and recreating the existing subnets, NAT Gateway, and ALB.

## 3. Trivy image scan flagged 5 `HIGH` CVEs inside `pip` and `ensurepip`

- **What happened:** Running `trivy fs` on `app/` passed clean, and every runtime package in our app (`fastapi`, `uvicorn`, `psycopg`, `pydantic`, Debian OS packages) had zero findings. Yet `trivy image` exited `1` with 5 `HIGH` CVEs in `msgpack` (`1.1.2`), `urllib3` (`2.7.0`), and `setuptools` (`70.3.0`).
- **Root cause:** Searching inside the built container showed those came from `pip/_vendor/` (both in `/opt/venv` and `/usr/local/lib/python3.13/site-packages`) and `/usr/local/lib/python3.13/ensurepip` shipped in the `python:3.13-slim` base image.
- **Fix:** Stripped `pip` from `/opt/venv` after installing `requirements.txt` in the builder stage and deleted `/usr/local/lib/python*/site-packages/pip*`, `ensurepip`, and `/usr/local/bin/pip*` in the runtime stage of `app/Dockerfile`. The runtime container shouldn't have a package manager anyway, and re-running Trivy returned `0` `CRITICAL`/`HIGH` findings.

## 4. GitHub Actions OIDC `AssumeRoleWithWebIdentity` failed

- **What happened:** On the first push to `main`, the `build-and-push` job failed with:
  `Error: Could not assume role with OIDC: Not authorized to perform sts:AssumeRoleWithWebIdentity`
  even though the repo name and branch in `terraform/bootstrap/locals.tf` matched `repo:chiranjibjha101/aws-ecs-devops-assignment:ref:refs/heads/main`.
- **Root cause:** Repositories created on GitHub after July 15, 2026 use an immutable OIDC `sub` claim format that embeds the numeric owner ID and repository ID:
  `repo:<owner>@<owner_id>/<repo>@<repo_id>:<context>`
- **Fix:** Queried GitHub's repo API (`owner.id = 118053823`, `id = 1500934156`) and updated `terraform/bootstrap/variables.tf` and `locals.tf` so both the standard and `@id` subject patterns are accepted in the IAM trust policies while still locking down `staging` vs `environment:production`.

## 5. Silent empty `task-def.json` in `deploy-production`

- **What happened:** After fixing OIDC, run `50227164710` passed tests, ECR push, and staging deploy (verified live on the staging ALB), then failed in `deploy-production` with:
  `Error: Failed to parse task definition file as JSON: task-def.json. Unexpected end of JSON input`
- **Root cause:** Production infrastructure (`envs/prod.tfvars`) had not been applied yet, so `aws ecs describe-task-definition --task-definition ecs-prod-devops-api` failed. Because the shell step piped straight into `jq` (`aws ... | jq ... > task-def.json`) without `set -euo pipefail`, bash swallowed the AWS CLI exit code and `jq` wrote a 0-byte `task-def.json`.
- **Fix:** Updated `.github/workflows/deploy.yml` to run with `set -euo pipefail` and write `raw-task-def.json` first before running `jq`, so any missing task definition or permission error fails immediately with the real AWS error message.

## 6. No `pip` on the local machine for running Python tests

- **What happened:** The host machine had Python `3.14.4` installed without `pip` (`No module named pip`), and `python:3.13` wheels were safer for `psycopg` and `fastapi` anyway.
- **Fix:** Instead of messing with system Python packages on the host, ran unit tests inside a disposable `python:3.13-slim` Docker container mounting `./app` read-only, and used the same container approach (`app/docker-compose.yml`) to verify `/health` against Postgres `16` locally.

## 7. Terraform `Module not installed` errors after adding `null-label` blocks

- **What happened:** Whenever a new `cloudposse/label/null` block was added inside a child module (like `alb_logs_label` in `modules/alb/locals.tf`), running `terraform validate` right away threw `Error: Module not installed` even though `cloudposse/label/null` was already downloaded for other modules.
- **Fix:** Each module instance in Terraform gets its own `.terraform/modules/` entry keyed by module path, so running `terraform init` (with `-backend-config=backend/staging.hcl`) after adding any new `module` block—even one referencing an already-used registry module—keeps validation working cleanly.

## 8. Name length limits and provider v6 deprecations

- **What happened:** Using `cloudposse/label/null` everywhere meant names like `ecs-staging-devops-alb-logs-857385469724-ap-south-1` could easily cross AWS's per-resource length caps (32 chars for ALBs and Target Groups, 63 chars for S3 buckets). Also, AWS Provider v6.75 deprecated `data.aws_region.current.name` in favor of `.region` and prefers standalone `aws_vpc_security_group_*_rule` resources over inline SG rules.
- **Fix:** Added explicit `id_length_limit = 32` on ALB/target group labels and `id_length_limit = 63` on S3 bucket labels, switched region lookups to `.region`, and kept SG and NACL rules as standalone resources.

## 9. ALB target health showing `unknown` right after ECS rolling deploys

- **What happened:** After the CI pipeline pushed a new revision to staging, the ECS console briefly showed the target health status as `unknown` even though `curl` against the ALB was responding fine.
- **Investigation:** Checked `aws elbv2 describe-target-health` and `aws ecs describe-services` events. During a rolling replacement (`deployment_minimum_healthy_percent = 100`, `maximum_percent = 200`), the newly registered target stays in `initial`/`unknown` until it passes 2 consecutive `/health` checks (`interval = 30s`, roughly a minute), and the ECS console view can hold stale status until refreshed. Looking directly at EC2 -> Target Groups (`ecs-staging-devops-tg`) confirmed `10.10.11.204:8080` was `healthy`.
