# Challenges & Resolutions

Notes on the actual snags I ran into while building and testing this, and what fixed them.

## 1. Port 8080 clash during local Compose testing

Tried bringing up `app/docker-compose.yml` locally to test `/health` with Postgres and immediately hit:
`Bind for 0.0.0.0:8080 failed: port is already allocated`
Something else on my machine was already using 8080. Switched the Compose port mapping to `"${APP_PORT:-8080}:8080"` so 8080 stays the default when free, and tested locally using `APP_PORT=18080`.

## 2. RDS `db.t4g.micro` out of capacity in `ap-south-1a` and `1b`

First time running `terraform apply` for staging RDS (`postgres 17.12` on `gp3`), AWS failed with:
`InvalidVPCNetworkStateFault: You can't create a db.t4g.micro database instance because no subnets exist in Availability Zones with sufficient capacity for VPC and storage type : gp3 for db.t4g.micro. Please first create at least one new subnet; choose from these Availability Zones: ap-south-1c.`

Our VPC had picked `ap-south-1a` and `ap-south-1b` via `slice(data.aws_availability_zones.available.names, 0, 2)`. Checked `aws rds describe-orderable-db-instance-options` for `postgres 17.12` + `gp3` and saw `db.t4g.micro` was only listed in `1b`/`1c` (with `1b` having no capacity) and `db.t4g.small` only in `1c`. `db.t3.micro` and `db.t3.small` were available across all three AZs (`1a`, `1b`, `1c`), so I updated `staging.tfvars` to `db.t3.micro` and `prod.tfvars` to `db.t3.small` instead of recreating the VPC subnets, NAT GW, and ALB.

## 3. Trivy image scan failing on `pip` and `ensurepip`

`trivy fs` on `app/` came back clean, and none of our runtime libraries (`fastapi`, `uvicorn`, `psycopg`, `pydantic`) or Debian packages had findings. Still, `trivy image` failed with 5 `HIGH` CVEs (`msgpack` 1.1.2, `urllib3` 2.7.0, `setuptools` 70.3.0).

Poking around inside the image showed they were coming from `pip/_vendor/` (in both `/opt/venv` and `/usr/local/lib/python3.13/site-packages`) plus `/usr/local/lib/python3.13/ensurepip` from the `python:3.13-slim` base image. Stripping `pip` from `/opt/venv` in the builder stage and deleting `pip*` and `ensurepip` from `/usr/local/` in the runtime stage cleared all 5 CVEs and kept the final image cleaner anyway.

## 4. GitHub Actions OIDC `AssumeRoleWithWebIdentity` error

First push to `main` failed right at AWS login in `build-and-push`:
`Error: Could not assume role with OIDC: Not authorized to perform sts:AssumeRoleWithWebIdentity`
even though `repo:chiranjibjha101/aws-ecs-devops-assignment:ref:refs/heads/main` looked exact.

Turned out repos created on GitHub after July 15, 2026 send an immutable `sub` claim with numeric owner and repo IDs baked in (`repo:<owner>@<owner_id>/<repo>@<repo_id>:<context>`). Grabbed the IDs from GitHub's repo API (`owner.id = 118053823`, `id = 1500934156`) and updated `terraform/bootstrap/variables.tf` and `locals.tf` so the trust policy accepts both formats while keeping staging and `environment:production` seperated.

## 5. Empty `task-def.json` error in `deploy-production`

After OIDC started working, workflow run `50227164710` passed tests, pushed to ECR, and deployed staging fine, then blew up in `deploy-production` with:
`Error: Failed to parse task definition file as JSON: task-def.json. Unexpected end of JSON input`

Because `envs/prod.tfvars` hadn't been applied in AWS yet, `aws ecs describe-task-definition --task-definition ecs-prod-devops-api` failed. Without `set -euo pipefail`, piping `aws ... | jq ... > task-def.json` hid the AWS CLI failure and wrote an empty file. Added `set -euo pipefail` and split it into writing `raw-task-def.json` first before `jq`, so any missing task definition errors out clearly on the AWS CLI step.

## 6. No `pip` on the local machine

The host only had `Python 3.14.4` without `pip` (`No module named pip`). Rather than installing global Python stuff on the host (and risking 3.14 wheel issues), I ran `pytest` inside a throwaway `python:3.13-slim` Docker container mounting `./app` read-only.

## 7. `Module not installed` after adding `null-label` inside child modules

Whenever I added a new `cloudposse/label/null` block inside a child module (like `alb_logs_label` inside `modules/alb/locals.tf`), `terraform validate` complained with `Module not installed` even though `null-label` was already downloaded for other modules. Terraform tracks downloaded modules per module path inside `.terraform/modules/`, so you still have to run `terraform init` after adding any new `module` block.

## 8. AWS name length limits and provider v6 changes

Chaining `cloudposse/label/null` produces long names like `ecs-staging-devops-alb-logs-857385469724-ap-south-1`, which can easily hit AWS caps (32 chars on ALBs and Target Groups, 63 chars on S3 buckets). Added `id_length_limit = 32` on ALB/TG labels and `63` on S3 labels. Also had to watch AWS Provider v6.75 changes like `data.aws_region.current.region` replacing `.name`, and keeping SG/NACL rules as standalone resources instead of inline blocks.

## 9. Target health showing `unknown` right after CI deploy

After `deploy-staging` pushed a new revision, the ECS console briefly showed target health as `unknown` even though `curl` to the ALB worked. Checking `aws elbv2 describe-target-health` and `aws ecs describe-services` events cleared it up: during a rolling deploy (`100%` min / `200%` max), new tasks sit in `initial`/`unknown` for ~60s until 2 consecutive `/health` checks at 30s intervals pass, and the ECS console caches stale status until refreshed. Checking `ecs-staging-devops-tg` directly under EC2 Target Groups showed `10.10.11.204:8080` as `healthy`.
