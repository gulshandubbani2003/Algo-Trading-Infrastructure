# ECR Repositories for Lambda Functions

locals {
  lambda_function_names = [
    # "client-order-execution",  # COMMENTED OUT - not needed
    "client-backtesting-lambda",
    "client-prompt-lambda",
    "client-logs-manager",
    "client-condition-validator",
    "client-trade-execution-lambda",
    "cronjob"
  ]

  # ECR repositories for EC2 services (from all scripts)
  ec2_service_names = [
    # From tusta_websocket.sh
    "apt-websocket-manager",
    "apt-websocket-server",
    
    # From debezium.sh
    "apt-kafka-consumer",
    
    # From tusta_backend_node.sh
    "apt-backend-node",
    "apt-backend-fastapi",
    
    # From indicator_systems.sh
    "tusta-ltp-service",
    "tusta-strategy-preprocessor",
    "tusta-strategy-evaluator",
    "tusta-strategy-loader",
    "tusta-market-data-service",
    
    # From system_monitering.sh and tusta_ltp_2.sh
    "apt-ltp-websocket",
    "apt-ltp-main",
    "apt-ltp-option-data",
    
    # From order_execution_1.sh and order_execution_2.sh
    "apt-position-update",
    "apt-active-users",
    
    # From position_manager.sh
    "position-maintenance-service",
    "service2-webhook-strategies",
    "service3-tg-sl-monitoring"
  ]
}

data "aws_caller_identity" "current" {}

data "aws_ecr_authorization_token" "ecr" {
  registry_id = data.aws_caller_identity.current.account_id
}

resource "aws_ecr_repository" "lambda_repos" {
  for_each = toset(local.lambda_function_names)

  name                 = each.value
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = each.value
    Environment = var.environment
    Service     = "lambda"
  }
}

# EC2 Service ECR Repositories
resource "aws_ecr_repository" "ec2_service_repos" {
  for_each = toset(local.ec2_service_names)

  name                 = each.value
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = each.value
    Environment = var.environment
    Service     = "ec2"
  }
}

# ECR Lifecycle Policy for Lambda repositories
resource "aws_ecr_lifecycle_policy" "lambda_repos" {
  for_each = toset(local.lambda_function_names)

  repository = aws_ecr_repository.lambda_repos[each.value].name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep latest image"
        selection = {
          tagStatus   = "tagged"
          tagPrefixList = ["latest"]
          countType   = "imageCountMoreThan"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# ECR Lifecycle Policy for EC2 service repositories
resource "aws_ecr_lifecycle_policy" "ec2_service_repos" {
  for_each = toset(local.ec2_service_names)

  repository = aws_ecr_repository.ec2_service_repos[each.value].name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep latest image"
        selection = {
          tagStatus   = "tagged"
          tagPrefixList = ["latest"]
          countType   = "imageCountMoreThan"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# ECR Repository Policy for Lambda repositories to allow Lambda service to pull images
resource "aws_ecr_repository_policy" "lambda_repos" {
  for_each = toset(local.lambda_function_names)

  repository = aws_ecr_repository.lambda_repos[each.value].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowLambdaService"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
      }
    ]
  })
}

# First, perform a single ECR login (avoids parallel login races)
resource "null_resource" "ecr_login" {
  triggers = {
    region        = var.aws_region
    account       = data.aws_caller_identity.current.account_id
    login_version = "v3"
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-lc"]
    command = <<-EOT
      set -euo pipefail
      region="${var.aws_region}"
      registry="${data.aws_ecr_authorization_token.ecr.proxy_endpoint}"
      registry="$${registry#https://}"

      # Ensure Docker daemon is available (retry a bit)
      for i in {1..30}; do
        if docker info >/dev/null 2>&1; then break; fi
        sleep 2
      done

      # Fresh login using AWS CLI password helper
      docker logout "$registry" >/dev/null 2>&1 || true
      aws ecr get-login-password --region "$region" | docker login --username AWS --password-stdin "$registry"
    EOT
  }
}

# Build and push all Lambda images sequentially to avoid parallel ECR logins
resource "null_resource" "ecr_push_all" {
  triggers = {
    image_version = "v1-arm64-3"
    account       = data.aws_caller_identity.current.account_id
    region        = var.aws_region
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-lc"]
    command = <<-EOT
      set -euo pipefail
      region="${var.aws_region}"
      account="${data.aws_caller_identity.current.account_id}"
      ecrBase="$${account}.dkr.ecr.$${region}.amazonaws.com"

      # Repos to build/push (from locals)
      repos=( ${join(" ", formatlist("%q", local.lambda_function_names))} )

      for repo in "$${repos[@]}"; do
        echo "Processing repo $repo"

        # Wait for repository to exist
        for i in {1..30}; do
          if aws ecr describe-repositories --repository-names "$repo" --region "$region" >/dev/null 2>&1; then
            break
          fi
          sleep 5
        done

        # Build single-arch (arm64) image locally as classic Docker image (no Image Index)
        docker buildx build --platform linux/arm64 --provenance=false --sbom=false --load -t "$ecrBase/$${repo}:latest" -f "docker/hello-lambda/Dockerfile" "docker/hello-lambda"

        # Push the single-arch image to ECR (Image artifact)
        docker push "$ecrBase/$${repo}:latest"
      done
    EOT
  }

  depends_on = [
    aws_ecr_repository.lambda_repos,
    null_resource.ecr_login
  ]
}