# Algo-Trading-Infrastructure – AWS Infrastructure & Deployment Automation

This repository contains the complete AWS infrastructure and deployment automation for a **low-latency, multi-service trading platform**.  
It combines **Terraform-based infrastructure-as-code**, **GitHub Actions–driven multi‑repo deployment**, and **fully automated EC2/Lambda rollout** for a production-grade, low-latency trading system.

The codebase is designed to be:
- **Deterministic**: One-command provisioning of VPC, compute, data, and networking.
- **Repeatable**: Idempotent Terraform + scripted deployment flows.
- **Operationally focused**: Built‑in database restore, Docker lifecycle management, and automated GitHub-based rollouts.

> Recommended repository name: **`algo-trading-infrastructure`**

---

## High‑Level Architecture

At a high level, this project provisions and manages:

- **Networking**
  - Single VPC (`10.0.0.0/16`) with:
    - 3 **public** subnets across AZs.
    - 3 **private** subnets across AZs.
  - Internet Gateway for public access.
  - (Optional) NAT and VPC endpoints (see `nat-endpoints/`, `vpc_endpoints.tf`).

- **Compute**
  - **EC2 (ARM / Graviton – `t4g.*`)** for core trading workloads:
    - WebSocket gateway node – client WebSocket ingress.
    - Debezium connector node – PostgreSQL change data capture.
    - Backend API node – core backend APIs.
    - Indicator/strategy engine node – strategy and indicator evaluation.
    - LTP (last traded price) nodes – low‑latency tick/price services.
    - Order execution nodes – order routing and execution.
    - Position manager node – position management microservices.
    - System monitoring node – infrastructure / system monitoring.
    - Redis node – Redis-based caching tier.

- **Database**
  - **RDS PostgreSQL 15.x** (`db.t4g.medium`, GP3, encrypted):
    - Logical replication enabled for Debezium.
    - Custom parameter group with WAL/replication tuning.
    - Automated backups with 7‑day retention.

- **Serverless**
  - Container‑based **AWS Lambda** functions (ECR images), including:
    - `client-prompt` – prompt-processing workflows.
    - `client-order-execution` – market‑hours order execution (with provisioned concurrency).
    - `client-backtesting-lambda` – historical strategy backtesting.
    - `client-logs-manager` – log ingestion / processing.
    - `client-condition-validator` – pre‑trade condition validation.
    - `client-trade-execution-lambda` – trade execution logic.
    - `cronjob` – scheduled housekeeping / orchestration.

- **Data & Messaging**
  - **S3** buckets for logs, backups, historical data, user data (see `s3.tf`).
  - **SQS** queues wired to Lambda functions for asynchronous workloads (see `sqs.tf`).

- **Routing & Scalability**
  - **Application Load Balancer (ALB)** fronting backend and LTP services (`alb.tf`).
  - **Auto Scaling Groups (ASGs)** with launch templates for:
    - backend node
    - LTP
    - indicator systems
    - position manager

- **Image & Artifact Management**
  - **ECR** repositories for:
    - Lambda container images.
    - EC2 microservice images (LTP, indicators, backend, order manager, etc.).
  - `ecrpush/` and `lambda_ecr_push/` scripts orchestrate build & push to ECR.

- **Observability & Operations**
  - IAM roles for EC2/Lambda with ECR + SSM permissions (`iam.tf`).
  - EC2 Scheduler Lambda (`ec2-scheduler-controller.py`) for start/stop automation.
  - Lambda concurrency controller (`client-lambda-concurrency-controller.js`) to dynamically manage provisioned concurrency during trading hours.
  - Docker cleanup automation across EC2 fleet (cron‑based).

---

## Terraform Layout

Core Terraform files:

- `main.tf` – AWS provider and shared data sources (AMIs, AZs).
- `variables.tf` – strongly‑typed configuration surface (region, instance classes, environment, ECR base URL, etc.).
- `vpc.tf` – VPC, public/private subnets, internet gateway, and route tables.
- `security_groups.tf` – security groups for EC2, RDS, Lambda (HTTP/S, WebSockets, microservices ports, PostgreSQL, Kafka, Redis, etc.).
- `ec2.tf` – EC2 instances and their user‑data scripts for each trading microservice.
- `rds.tf` – RDS PostgreSQL instance, subnet group, parameter group, encryption, backup policy.
- `lambda.tf` – Lambda IAM role/policies, archive packaging, Lambda functions, and EventBridge schedules.
- `ecr.tf` – ECR repositories for all Lambda and EC2 container images.
- `s3.tf` – S3 buckets for logs/data with encryption and public‑access blocks.
- `sqs.tf` – SQS queues for Lambda event sources.
- `alb.tf` – ALB, target groups, launch templates, Auto Scaling Groups, and ALB/ASG outputs.
- `vpc_endpoints.tf` / `nat-endpoints/*.tf` – optional VPC endpoints and NAT resources.
- `outputs.tf` – structured outputs:
  - VPC/subnet IDs.
  - EC2 instance ids and IPs.
  - RDS endpoints.
  - Lambda names/ARNs.
  - SQS queues, S3 buckets, ECR repositories.
  - ALB DNS, target group ARNs, and ASG names.

Configuration files:

- `terraform.tfvars` – environment‑specific values (region, key name, DB credentials, `enable_rds`, ECR base URL, etc.).
- `versions.tf` – Terraform and provider version constraints.

---

## Automation & Scripts Overview

Key scripts at the repository root:

- `install.sh` – **one‑shot EC2/bootstrap setup**:
  - Installs Docker, Docker Compose, Git, Node.js, Python, Terraform, AWS CLI v2, jq, PostgreSQL client, and build toolchain.
  - Clones/updates this repository on the host.
  - Normalizes permissions and marks all `.sh` as executable.
  - Intended for provisioning a “deployment workstation” (e.g., bastion/jump host).

- `complete_deploy.sh` – **end‑to‑end infrastructure + application deployment orchestrator** (see detailed flow below).

- `deploy_latest_images.sh` – redeploys latest Docker images to all EC2 instances:
  - Reads instance IPs from Terraform outputs.
  - Logs into ECR, stops existing containers, pulls latest images, and restarts the correct services per role.
  - Supports `--status`, `--dry-run`, and per‑instance deployment.

- `all.sh` – parameterized executor for `ecrpush/` scripts:
  - Loads root `.env`.
  - Normalizes and injects `AWS_ACCOUNT_ID` into all `ecrpush/*.sh`.
  - Executes every ECR push script in a controlled, ordered fashion.

- `github-deploy.sh` – **multi‑repo deploy trigger**:
  - Drives GitHub Actions `workflow_dispatch` for multiple downstream application repos (backend, indicators, LTP, position manager, Debezium listeners, etc.).
  - Supports multiple logical environments (e.g. `smc`, `tradesmart`, `tradebulls`, `devclients`).
  - Uses GitHub CLI where available, otherwise falls back to the GitHub REST API.

Additional automation:

- `ec2-scheduler-controller.py` – Lambda to start/stop EC2 instances via EventBridge schedules, with intelligent filtering (e.g., excluding specific backend nodes and respecting current instance state).
- `client-lambda-concurrency-controller.js` – Lambda that enables/disables **provisioned concurrency** for `client-order-execution` based on **IST trading window** (09:15–15:30).
- `run_ecrpush_all.sh`, `ecrpush/*.sh` – build and push all EC2 microservice images.
- `lambda_ecr_push/run_all_ecr_push.sh`, `lambda_ecr_push/*.sh` – build and push all Lambda container images.

---

## End‑to‑End Deployment Workflow (`complete_deploy.sh`)

The `complete_deploy.sh` script models a **production deployment pipeline** over raw AWS + Terraform.  
It is intentionally defensive (strict error handling, preflight checks) and decomposed into clear, testable steps.

### 0. Pre‑flight

1. **Environment detection**
   - Resolves `ROOT_DIR` to the repository root.
   - Ensures `jq` is installed (hard‑fail if missing).

2. **SSH key discovery**
   - Auto‑detects the first `*.pem` file in the repo root.
   - Sets `chmod 400` on the key to satisfy SSH restrictions.

3. **Line ending normalization**
   - Runs `fix_line_endings_all`:
     - Converts CRLF → LF for all `*.sh`, `*.tf`, and `.env` files to make the scripts Terraform‑ and Linux‑safe.

### 1. Infrastructure Provisioning (Terraform)

`terraform_deploy()`:

1. `terraform init`  
2. `terraform plan`  
3. `terraform apply -auto-approve`  

All core AWS resources (VPC, subnets, security groups, EC2, RDS, Lambda, ALB/ASG, S3, SQS, ECR, IAM) are converged to the desired state in a single apply.

### 1.5–1.7. Post‑Terraform Environment Wiring

These steps translate Terraform outputs into runtime configuration consumed by downstream scripts and services:

1. `update_env_with_rds()`  
   - Executes `update_env_with_rds.sh`.
   - Extracts the RDS endpoint from Terraform outputs and injects it into `.env`.

2. `update_env_with_ec2_ips()`  
   - Executes `update_env_with_ec2_ips.sh`.
   - Adds EC2 Elastic IPs / public IPs into `.env` for later use (e.g., deployments, monitoring).

3. `update_redis_host()`  
   - Executes `redis_change.sh`.
   - Updates Redis host (private DNS) inside `ecrpush/.env`, ensuring EC2‑based Redis is correctly wired to all containerized services.

### 1.8. GitHub Repository Variable Synchronization

`update_github_repo_variables()`:

1. Reads `terraform output -json ec2_instances`.
2. Maps instance IDs to a set of **application repositories** such as:
   - indicator system services
   - PostgreSQL change-data-capture listeners
   - backend API services
   - order manager services
   - LTP/WebSocket gateway services
   - position manager microservices
3. For each repo, calls the GitHub REST API to **create or update** an `EC2_INSTANCE_ID` Actions variable.
4. This allows downstream GitHub Actions workflows to dynamically target the correct EC2 instance for deployment, without hardcoding instance IDs.

*(In practice, you should override any hardcoded tokens in the script with environment‑provided secrets before publishing.)*

### 1.9. Fleet‑Wide Docker Cleanup Automation

`setup_docker_cleanup()`:

1. Consumes `terraform output -json ec2_instances`.
2. Splits EC2 instances into:
   - **Private subnet** instances – managed via AWS SSM.
   - **Public subnet** instances – managed via direct SSH.
3. Installs a **daily cron job** on each instance:
   - Generates a dedicated `docker-cleanup.sh` that performs:
     - `docker image prune -a -f`
     - `docker system prune -af --volumes`
     - `docker system df` for reporting.
   - Writes to `~/docker-cleanup.log` with timestamped entries.
4. Ensures `cronie`/`crond` is installed and running, and that the cron entry is unique per user.

This step addresses long‑term disk growth and operational hygiene on all Docker hosts.

### 2. Database Restoration

`database_restore()`:

1. Executes `restore_database_auto.sh`.
2. Uses the configured PostgreSQL credentials and RDS endpoint to restore from `client_backup.dump` (or another configured backup).
3. Validates completion and fails the pipeline on error.

This stage ensures the trading platform starts with a **consistent database snapshot**.

### 2.5–2.6. Lambda Image Pipeline (ECR)

1. `fix_lambda_ecr_scripts()`:
   - Normalizes line endings in `lambda_ecr_push/*.sh` and `.env`.
   - Ensures all push scripts are executable.

2. `lambda_ecr_push()`:
   - Runs `lambda_ecr_push/run_all_ecr_push.sh`.
   - Builds and pushes container images for all Lambda functions to ECR, using the `ecr_repository_url`/account configuration.

### 2.7. Application Deployments via GitHub Actions

`deploy_all_repos()`:

1. Delegates to `github-deploy.sh <env>` (e.g. `smc`, `tradesmart`).
2. For each application repository, triggers a `workflow_dispatch` on `deploy.yml` (branch `dev`) with the selected environment.
3. Uses GitHub CLI when available, otherwise uses the GitHub API directly.
4. Provides a crisp summary of successes/failures across all repos.

This effectively models a **centralized release manager** for a fleet of service repositories.

### 2.8. ALB & Auto Scaling Health

`alb_asg_setup()`:

1. Reads `alb_arn` and `alb_dns` from Terraform outputs.
2. Polls ALB state via AWS CLI until it becomes `active` (bounded wait).
3. Surfaces the final ALB DNS name for use by clients, monitoring, or DNS mapping.

### 3–4. Optional Direct ECR/EC2 Rollout

The script defines but currently comments out two additional steps:

- `ecr_push()` – runs `run_ecrpush_all.sh` to build and push all EC2 service images to ECR.
- `ec2_deploy()` – runs `deploy_latest_images.sh` to:
  - Discover all EC2 instances via Terraform outputs.
  - SSH into each instance and pull + restart the correct containers.

These functions provide an alternative to GitHub Actions–driven deployment, suitable for direct operations or air‑gapped environments.

### 5. Finalization

On success, `complete_deploy.sh`:

- Prints a deployment summary, including recommended follow‑up commands:
  - `./deploy_latest_images.sh --status` – to verify container status across instances.
  - Direct SSH and Docker log inspection guidance.

---

## EC2 Deployment Script (`deploy_latest_images.sh`)

Although optional in the main workflow, `deploy_latest_images.sh` is a self‑contained, production‑oriented EC2 deployment tool:

- Requires:
  - A valid SSH key (`test.pem` by default, configurable).
  - Terraform state with EC2 outputs.
  - AWS CLI, Terraform, and `jq` installed.
  - Images already pushed to the configured ECR registry.
- For each EC2 instance:
  - Logs into ECR using the instance IAM role.
  - Gracefully stops and removes running containers.
  - Pulls the appropriate images for that instance role.
  - Starts containers with stable naming and ports (per service type).
- Provides:
  - `--status` – health check across all instances via `docker ps`.
  - `--dry-run` – prints intended actions without making changes.
  - `-i/--instance` – scoped deployment for a single instance.

---

## EC2 Setup Script (`install.sh`)

`install.sh` is designed to bootstrap an EC2 machine into a **fully capable deployment workstation**:

- Installs:
  - Docker + Docker Compose.
  - Git, curl, wget, unzip, jq, PostgreSQL client.
  - Python 3 + pip, build toolchain, Node.js + npm.
  - Terraform (pinned version).
  - AWS CLI v2.
  - `pipx` and `pyarmor` (for Python obfuscation if needed).
- Clones or updates this repository under the actual user’s home directory.
- Normalizes ownership/permissions and marks all shell scripts as executable.
- Prints an explicit “next steps” guide:
  - `newgrp docker`
  - `cd ~/clinet-deploy`
  - `sudo ./complete_deploy.sh`

---

## Security & Operational Considerations

- **Encryption**
  - RDS storage and EBS volumes are encrypted.
  - S3 buckets enforce SSE (AES‑256) and block public access.

- **Network Hardening**
  - Separate public and private subnets.
  - Security groups scoped by role (web, database, microservices ports, Kafka, Redis, etc.).

- **IAM**
  - Dedicated IAM roles for EC2 and Lambda with:
    - ECR read permissions for images.
    - SSM permissions for fleet management.
    - RDS monitoring roles when `enable_rds` is `true`.

- **Secrets**
  - Before publishing externally:
    - Move any tokens/API keys out of scripts and into environment variables or secret managers (AWS SSM Parameter Store, Secrets Manager, or GitHub Encrypted Secrets).
    - Treat this repository as an infrastructure blueprint; never commit live credentials.

---

## Getting Started

### Prerequisites

- AWS account with permissions to create:
  - VPC, EC2, RDS, Lambda, S3, SQS, ECR, ALB/ASG, IAM, and EventBridge.
- Tools on your deployment machine (or bootstrap via `install.sh`):
  - Terraform ≥ 1.0.
  - AWS CLI v2.
  - `jq`, `git`, `docker`, `docker-compose`.
- SSH key pair registered in the target region (e.g. `ap-south-1`).
- PostgreSQL client (`psql` / `pg_restore`) for database restore.
- A database dump (`client_backup.dump` or equivalent).

### One‑Time Setup

1. **Clone the repository**

```bash
git clone <your-fork-or-origin-url>.git
cd clinet-deploy
```

2. **Configure Terraform variables**

```bash
cp terraform.tfvars terraform.tfvars.local  # or copy from example if available
# Edit terraform.tfvars/local to match your environment:
# - aws_region
# - key_name
# - db_username / db_password / db_name
# - enable_rds
# - ecr_repository_url / AWS account id
```

3. **Bootstrap a deployment host (optional)**

On a fresh EC2 host (ARM), you can run:

```bash
sudo ./install.sh
```

This installs all prerequisites and clones/updates the repo.

### Full Deployment

From the repository root:

```bash
sudo ./complete_deploy.sh smc   # or another supported environment
```

This performs:
- Terraform apply.
- Environment wiring (RDS/EC2/Redis addresses).
- Database restore.
- Lambda image build & push.
- GitHub‑driven deployments to application repos.
- ALB readiness check and Docker cleanup cron setup.

### Post‑Deployment Checks

- Verify EC2 containers:

```bash
./deploy_latest_images.sh --status
```

- Inspect Terraform outputs:

```bash
terraform output
terraform output alb_dns
terraform output ec2_instances
terraform output rds_endpoint
```

---

## How to Present This Project (Resume / Portfolio)

When referencing this repository for senior SDE roles:

- Emphasize:
  - **End‑to‑end AWS infrastructure ownership** (VPC → ALB/ASG → EC2/Lambda → RDS/S3/SQS/ECR).
  - **Production‑grade deployment automation** via `complete_deploy.sh` and GitHub Actions integration.
  - **Operational focus**: Docker cleanup cron, EC2 scheduler Lambda, Lambda concurrency management, database restore automation.
  - **Cost‑aware design**: ARM (`t4g.*`), GP3 storage, and provisioned concurrency only during market hours.
- Position it as:
  - “Designed and implemented a fully automated AWS infrastructure and deployment pipeline for a multi‑service trading platform, including Terraform IaC, CI/CD integration to multiple application repositories, and operational tooling for database restore, container lifecycle, and fleet management.”

This README is intended to be GitHub‑ready and self‑contained so reviewers can understand the system design and your role in it without digging into individual modules first.


