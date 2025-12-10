# Lambda Functions

# Discover AWS account id for ECR image URIs (declared in ecr.tf)

# Always build the scheduler ZIP from the Python source so no manual zipping is needed
data "archive_file" "ec2_scheduler_zip" {
  type        = "zip"
  source_file = "${path.module}/ec2-scheduler-controller.py"
  output_path = "${path.module}/ec2-scheduler-controller.zip"
}

# Build the concurrency controller ZIP from the JavaScript source
data "archive_file" "concurrency_controller_zip" {
  type        = "zip"
  source_file = "${path.module}/client-lambda-concurrency-controller.js"
  output_path = "${path.module}/client-lambda-concurrency-controller.zip"
}

# Build the test orchestrator ZIP from the JavaScript source
data "archive_file" "test_orchestrator_zip" {
  type        = "zip"
  source_file = "${path.module}/client-lambda-test-orchestrator.js"
  output_path = "${path.module}/client-lambda-test-orchestrator.zip"
}

# Build the EC2 test orchestrator ZIP from the JavaScript source
data "archive_file" "ec2_test_orchestrator_zip" {
  type        = "zip"
  source_file = "${path.module}/client-ec2-test-orchestrator.js"
  output_path = "${path.module}/client-ec2-test-orchestrator.zip"
}

# IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "${var.vpc_name}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-lambda-role"
    Environment = var.environment
  }
}

# IAM Policy for Lambda basic execution (CloudWatch Logs)
resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# IAM Policy for VPC access
resource "aws_iam_role_policy" "lambda_vpc" {
  name = "${var.vpc_name}-lambda-vpc-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for ECR image pull
resource "aws_iam_role_policy" "lambda_ecr" {
  name = "${var.vpc_name}-lambda-ecr-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for SQS access
resource "aws_iam_role_policy" "lambda_sqs" {
  name = "${var.vpc_name}-lambda-sqs-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for S3 access (used by Logs Manager and others)
resource "aws_iam_role_policy" "lambda_s3" {
  name = "${var.vpc_name}-lambda-s3-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListAllMyBuckets",
          "s3:HeadBucket"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:ListBucketMultipartUploads"
        ]
        Resource = "arn:aws:s3:::*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts",
          "s3:CreateMultipartUpload",
          "s3:PutObjectAcl",
          "s3:GetObjectAcl"
        ]
        Resource = "arn:aws:s3:::*/*"
      }
    ]
  })
}

# IAM Role for EC2 Scheduler Lambda
resource "aws_iam_role" "ec2_scheduler_role" {
  name = "${var.vpc_name}-ec2-scheduler-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-ec2-scheduler-role"
    Environment = var.environment
  }
}

# IAM Policy for EC2 Scheduler Lambda - Basic execution
resource "aws_iam_role_policy_attachment" "ec2_scheduler_basic" {
  role       = aws_iam_role.ec2_scheduler_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# IAM Policy for EC2 Scheduler Lambda - EC2 permissions
resource "aws_iam_role_policy" "ec2_scheduler_ec2" {
  name = "${var.vpc_name}-ec2-scheduler-ec2-policy"
  role = aws_iam_role.ec2_scheduler_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:DescribeInstances"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for EC2 Scheduler Lambda - VPC access (needed for Lambda creation)
resource "aws_iam_role_policy" "ec2_scheduler_vpc" {
  name = "${var.vpc_name}-ec2-scheduler-vpc-policy"
  role = aws_iam_role.ec2_scheduler_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for EC2 Scheduler Lambda - CloudWatch Logs permissions (needed for Lambda creation)
resource "aws_iam_role_policy" "ec2_scheduler_logs" {
  name = "${var.vpc_name}-ec2-scheduler-logs-policy"
  role = aws_iam_role.ec2_scheduler_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Role for Lambda Concurrency Controller
resource "aws_iam_role" "concurrency_controller_role" {
  name = "${var.vpc_name}-concurrency-controller-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-concurrency-controller-role"
    Environment = var.environment
  }
}

# IAM Policy for Concurrency Controller Lambda - Basic execution
resource "aws_iam_role_policy_attachment" "concurrency_controller_basic" {
  role       = aws_iam_role.concurrency_controller_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# IAM Policy for Concurrency Controller Lambda - Lambda permissions
resource "aws_iam_role_policy" "concurrency_controller_lambda" {
  name = "${var.vpc_name}-concurrency-controller-lambda-policy"
  role = aws_iam_role.concurrency_controller_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:PutProvisionedConcurrencyConfig",
          "lambda:DeleteProvisionedConcurrencyConfig",
          "lambda:ListVersionsByFunction"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Role for Lambda Test Orchestrator
resource "aws_iam_role" "test_orchestrator_role" {
  name = "${var.vpc_name}-test-orchestrator-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-test-orchestrator-role"
    Environment = var.environment
  }
}

# IAM Policy for Test Orchestrator Lambda - Basic execution
resource "aws_iam_role_policy_attachment" "test_orchestrator_basic" {
  role       = aws_iam_role.test_orchestrator_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# IAM Policy for Test Orchestrator Lambda - Lambda invoke permissions
resource "aws_iam_role_policy" "test_orchestrator_lambda" {
  name = "${var.vpc_name}-test-orchestrator-lambda-policy"
  role = aws_iam_role.test_orchestrator_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = [
          aws_lambda_function.client_prompt.arn,
          "${aws_lambda_function.client_prompt.arn}:*",
          aws_lambda_function.client_condition_validator.arn,
          "${aws_lambda_function.client_condition_validator.arn}:*",
          aws_lambda_function.client_logs_manager.arn,
          "${aws_lambda_function.client_logs_manager.arn}:*",
          aws_lambda_function.client_backtesting.arn,
          "${aws_lambda_function.client_backtesting.arn}:*",
          aws_lambda_function.client_trade_execution_lambda.arn,
          "${aws_lambda_function.client_trade_execution_lambda.arn}:*"
        ]
      }
    ]
  })
}

# IAM Role for EC2 Test Orchestrator Lambda
resource "aws_iam_role" "ec2_test_orchestrator_role" {
  name = "${var.vpc_name}-ec2-test-orchestrator-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-ec2-test-orchestrator-role"
    Environment = var.environment
  }
}

# IAM Policy for EC2 Test Orchestrator Lambda - Basic execution
resource "aws_iam_role_policy_attachment" "ec2_test_orchestrator_basic" {
  role       = aws_iam_role.ec2_test_orchestrator_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}


# Common locals for image URIs
locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = var.aws_region

  ecr_base = "${local.account_id}.dkr.ecr.${local.region}.amazonaws.com"

  # Keys match local.sqs_queues in sqs.tf for SQS -> Lambda wiring
  lambda_targets_by_queue = {
    # "client-order-execution" = {  # COMMENTED OUT - not needed
    #   name    = aws_lambda_function.client_order_execution.function_name
    #   version = aws_lambda_function.client_order_execution.version
    # }
    "client-prompt-lambda" = {
      name    = aws_lambda_function.client_prompt.function_name
      version = aws_lambda_function.client_prompt.version
    }
    "client-logs-manager" = {
      name    = aws_lambda_function.client_logs_manager.function_name
      version = aws_lambda_function.client_logs_manager.version
    }
    "client-condition-validator" = {
      name    = aws_lambda_function.client_condition_validator.function_name
      version = aws_lambda_function.client_condition_validator.version
    }
    "client-backtesting-lambda" = {
      name    = aws_lambda_function.client_backtesting.function_name
      version = aws_lambda_function.client_backtesting.version
    }
  }
}

# 1) client-ec2-scheduler-controller -> ZIP package type for EventBridge scheduling
resource "aws_lambda_function" "client_ec2_scheduler_controller" {
  function_name = "client-ec2-scheduler-controller"
  role          = aws_iam_role.ec2_scheduler_role.arn
  package_type  = "Zip"
  filename         = data.archive_file.ec2_scheduler_zip.output_path
  source_code_hash = data.archive_file.ec2_scheduler_zip.output_base64sha256
  handler       = "ec2-scheduler-controller.handler"
  runtime       = "python3.9"
  timeout       = 300
  memory_size   = 128

  # No VPC config for scheduler function - it needs internet access to manage EC2

  tags = {
    Name        = "client-ec2-scheduler-controller"
    Environment = var.environment
    Service     = "ec2-scheduler"
  }

  depends_on = [
    aws_iam_role_policy_attachment.ec2_scheduler_basic,
    aws_iam_role_policy.ec2_scheduler_ec2,
    aws_iam_role_policy.ec2_scheduler_vpc,
    aws_iam_role_policy.ec2_scheduler_logs
  ]
}

# 2) client-lambda-concurrency-controller -> ZIP package type for EventBridge scheduling
resource "aws_lambda_function" "client_lambda_concurrency_controller" {
  function_name = "client-lambda-concurrency-controller"
  role          = aws_iam_role.concurrency_controller_role.arn
  package_type  = "Zip"
  filename         = data.archive_file.concurrency_controller_zip.output_path
  source_code_hash = data.archive_file.concurrency_controller_zip.output_base64sha256
  handler       = "client-lambda-concurrency-controller.handler"
  runtime       = "nodejs18.x"
  timeout       = 300
  memory_size   = 128

  # No VPC config for concurrency controller - it needs internet access to manage Lambda functions

  tags = {
    Name        = "client-lambda-concurrency-controller"
    Environment = var.environment
    Service     = "lambda-concurrency"
  }

  depends_on = [
    aws_iam_role_policy_attachment.concurrency_controller_basic,
    aws_iam_role_policy.concurrency_controller_lambda
  ]
}

# 3) client-lambda-test-orchestrator -> ZIP package type for EventBridge scheduling
resource "aws_lambda_function" "client_lambda_test_orchestrator" {
  function_name = "client-lambda-test-orchestrator"
  role          = aws_iam_role.test_orchestrator_role.arn
  package_type  = "Zip"
  filename         = data.archive_file.test_orchestrator_zip.output_path
  source_code_hash = data.archive_file.test_orchestrator_zip.output_base64sha256
  handler       = "client-lambda-test-orchestrator.handler"
  runtime       = "nodejs18.x"
  timeout       = 300
  memory_size   = 256

  # No VPC config for test orchestrator - it needs internet access to invoke other lambdas

  tags = {
    Name        = "client-lambda-test-orchestrator"
    Environment = var.environment
    Service     = "lambda-test-orchestrator"
  }

  depends_on = [
    aws_iam_role_policy_attachment.test_orchestrator_basic,
    aws_iam_role_policy.test_orchestrator_lambda
  ]
}

# 4) client-ec2-test-orchestrator -> ZIP package type for EventBridge scheduling
resource "aws_lambda_function" "client_ec2_test_orchestrator" {
  function_name = "client-ec2-test-orchestrator"
  role          = aws_iam_role.ec2_test_orchestrator_role.arn
  package_type  = "Zip"
  filename         = data.archive_file.ec2_test_orchestrator_zip.output_path
  source_code_hash = data.archive_file.ec2_test_orchestrator_zip.output_base64sha256
  handler       = "client-ec2-test-orchestrator.handler"
  runtime       = "nodejs18.x"
  timeout       = 300
  memory_size   = 512

  # Environment variables for domain and auth token
  environment {
    variables = {
      DOMAIN_NAME = var.environment == "production" ? "smc.api.atoms.trade" : ""
      LOGIN_AUTH_TOKEN = "rehan"
      HEALTH_CHECK_PATH = "/ping"
    }
  }

  # No VPC config for test orchestrator - it needs internet access to test services

  tags = {
    Name        = "client-ec2-test-orchestrator"
    Environment = var.environment
    Service     = "ec2-test-orchestrator"
  }

  depends_on = [
    aws_iam_role_policy_attachment.ec2_test_orchestrator_basic
  ]
}

 

# SQS Event Source Mappings for Lambda Functions

## SQS Event Source Mappings intentionally omitted until queues are defined

# 2) client-order-execution -> client-order-execution:latest (COMMENTED OUT - not needed)
# resource "aws_lambda_function" "client_order_execution" {
#   function_name = "client-order-execution"
#   role          = aws_iam_role.lambda_role.arn
#   package_type  = "Image"
#   image_uri     = "${local.ecr_base}/client-order-execution:latest"
#   architectures = ["arm64"]
#   timeout       = 300
#   memory_size   = 2048
#   publish       = true

#   vpc_config {
#     subnet_ids         = aws_subnet.private[*].id
#     security_group_ids = [aws_security_group.lambda.id]
#   }

#   tags = {
#     Name        = "client-order-execution"
#     Environment = var.environment
#   }

#   depends_on = [null_resource.ecr_push_all]

# }

# 3) client-backtesting-lambda -> client-backtesting-lambda:latest
resource "aws_lambda_function" "client_backtesting" {
  function_name = "client-backtesting-lambda"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/client-backtesting-lambda:latest"
  architectures = ["arm64"]
  timeout       = 300
  memory_size   = 2048
  publish       = true

  # No VPC config - Lambda needs internet access for external APIs and RDS is publicly accessible

  tags = {
    Name        = "client-backtesting-lambda"
    Environment = var.environment
  }

  depends_on = [null_resource.ecr_push_all]

}

# 4) client-prompt-lambda -> client-prompt-lambda:latest
resource "aws_lambda_function" "client_prompt" {
  function_name = "client-prompt-lambda"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/client-prompt-lambda:latest"
  architectures = ["arm64"]
  timeout       = 300
  memory_size   = 1024
  publish       = true

  # No VPC config - Lambda needs internet access for external APIs (Anthropic, Google) and RDS is publicly accessible

  tags = {
    Name        = "client-prompt-lambda"
    Environment = var.environment
  }

  depends_on = [null_resource.ecr_push_all]

}

# 5) client-logs-manager -> client-logs-manager:latest
resource "aws_lambda_function" "client_logs_manager" {
  function_name = "client-logs-manager"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/client-logs-manager:latest"
  architectures = ["arm64"]
  timeout       = 300
  memory_size   = 1024
  publish       = true

  # No VPC config - Lambda needs internet access for S3 and external services, RDS is publicly accessible

  tags = {
    Name        = "client-logs-manager"
    Environment = var.environment
  }

  depends_on = [null_resource.ecr_push_all]

}

# 6) client-Condition-Validator -> client-Condition-Validator:latest
resource "aws_lambda_function" "client_condition_validator" {
  function_name = "client-condition-validator"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/client-condition-validator:latest"
  architectures = ["arm64"]
  timeout       = 300
  memory_size   = 1024
  publish       = true

  # No VPC config - Lambda needs internet access for external APIs (Gemini) and RDS is publicly accessible

  tags = {
    Name        = "client-condition-validator"
    Environment = var.environment
  }

  depends_on = [null_resource.ecr_push_all]

}

# 7) client-trade-execution-lambda -> client-trade-execution-lambda:latest
resource "aws_lambda_function" "client_trade_execution_lambda" {
  function_name = "client-trade-execution-lambda"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/client-trade-execution-lambda:latest"
  architectures = ["arm64"]
  timeout       = 900
  memory_size   = 512
  publish       = true

  # No VPC config - Lambda needs internet access for external services and RDS is publicly accessible

  tags = {
    Name        = "client-trade-execution-lambda"
    Environment = var.environment
  }

  depends_on = [null_resource.ecr_push_all]

}

# 8) cronjob -> cronjob:latest
resource "aws_lambda_function" "cronjob" {
  function_name = "cronjob"
  role          = aws_iam_role.lambda_role.arn
  package_type  = "Image"
  image_uri     = "${local.ecr_base}/cronjob:latest"
  architectures = ["arm64"]
  timeout       = 300
  memory_size   = 512
  publish       = true

  # No VPC config - Lambda needs internet access for external services and RDS is publicly accessible

  tags = {
    Name        = "cronjob"
    Environment = var.environment
    Service     = "cronjob"
  }

  depends_on = [null_resource.ecr_push_all]

}

# Alias that pins SQS to a published version (kept for backward compatibility)
resource "aws_lambda_alias" "live" {
  for_each         = local.lambda_targets_by_queue
  name             = "live"
  function_name    = each.value.name
  function_version = each.value.version
  description      = "Live alias pinned to published version"
}

# SQS -> Lambda wiring (directly to function versions)
resource "aws_lambda_event_source_mapping" "sqs" {
  for_each                           = local.sqs_queues
  event_source_arn                   = aws_sqs_queue.lambda_queues[each.key].arn
  function_name                      = each.key == "client-prompt-lambda" ? aws_lambda_function.client_prompt.arn : each.key == "client-logs-manager" ? aws_lambda_function.client_logs_manager.arn : each.key == "client-condition-validator" ? aws_lambda_function.client_condition_validator.arn : aws_lambda_function.client_backtesting.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  enabled                            = true
}