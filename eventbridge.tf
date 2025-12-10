# EventBridge Scheduler for EC2 Start/Stop
# EventBridge Scheduler for EC2 Start/Stop

# IAM Role for EventBridge Scheduler
resource "aws_iam_role" "scheduler_role" {
  name = "${var.vpc_name}-scheduler-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "scheduler.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-scheduler-role"
    Environment = var.environment
  }
}

# Instances targeted by the EC2 start/stop scheduler
locals {
  scheduler_instances = [
    aws_instance.tusta_websocket.id,
    aws_instance.debezium.id,
    aws_instance.indicator_systems.id,
    aws_instance.system_monitering.id,
    aws_instance.tusta_ltp_2.id,
    aws_instance.order_execution_1.id,
    aws_instance.order_execution_2.id,
    aws_instance.position_manager.id
  ]
}

# IAM Policy for EventBridge Scheduler - Lambda invoke permissions
resource "aws_iam_role_policy" "scheduler_lambda" {
  name = "${var.vpc_name}-scheduler-lambda-policy"
  role = aws_iam_role.scheduler_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = [
          aws_lambda_function.client_ec2_scheduler_controller.arn,
          "${aws_lambda_function.client_ec2_scheduler_controller.arn}:*",
          aws_lambda_function.client_lambda_concurrency_controller.arn,
          "${aws_lambda_function.client_lambda_concurrency_controller.arn}:*",
          aws_lambda_function.cronjob.arn,
          "${aws_lambda_function.cronjob.arn}:*",
          aws_lambda_function.client_lambda_test_orchestrator.arn,
          "${aws_lambda_function.client_lambda_test_orchestrator.arn}:*",
          aws_lambda_function.client_ec2_test_orchestrator.arn,
          "${aws_lambda_function.client_ec2_test_orchestrator.arn}:*",
          aws_lambda_function.client_trade_execution_lambda.arn,
          "${aws_lambda_function.client_trade_execution_lambda.arn}:*"
        ]
      }
    ]
  })
}

# EventBridge Scheduler - Start EC2 at 9:15 AM (Monday-Friday)
resource "aws_scheduler_schedule" "start_ec2_915am" {
  name       = "client-start-ec2-915am"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(15 9 ? * MON-FRI *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_ec2_scheduler_controller.arn
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      action = "start"
      instances = local.scheduler_instances
    })
  }

}

# EventBridge Scheduler - Stop EC2 at 3:30 PM (Monday-Friday)
resource "aws_scheduler_schedule" "stop_ec2_330pm" {
  name       = "client-stop-ec2-330pm"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(30 15 ? * MON-FRI *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_ec2_scheduler_controller.arn
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      action = "stop"
      instances = local.scheduler_instances
    })
  }

}

# EventBridge Scheduler - Enable Lambda Concurrency at 9:15 AM (Monday-Friday)
resource "aws_scheduler_schedule" "enable_lambda_concurrency_915am" {
  name       = "client-start-lambdas-915am"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(15 9 ? * MON-FRI *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_lambda_concurrency_controller.arn
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      action = "enable"
    })
  }
}

# EventBridge Scheduler - Disable Lambda Concurrency at 3:30 PM (Monday-Friday)
resource "aws_scheduler_schedule" "disable_lambda_concurrency_330pm" {
  name       = "client-stop-lambdas-330pm"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(30 15 ? * MON-FRI *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_lambda_concurrency_controller.arn
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      action = "disable"
    })
  }
}

# EventBridge Scheduler - Cronjob Lambda (db-cronjob-test)
# NOTE: Update the schedule_expression below to your desired cron schedule
resource "aws_scheduler_schedule" "db_cronjob_test" {
  name       = "db-cronjob-test"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  # Schedule: Run daily at 12:01 AM IST
  # cron(minute hour day-of-month month day-of-week year)
  schedule_expression = "cron(1 0 * * ? *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.cronjob.arn
    role_arn = aws_iam_role.scheduler_role.arn

    # Optional: Pass input to Lambda if needed
    # input = jsonencode({
    #   action = "run"
    # })
  }
}

# EventBridge Scheduler - Lambda Test Orchestrator at 10:00 AM (Daily)
resource "aws_scheduler_schedule" "lambda_test_orchestrator_10am" {
  name       = "client-lambda-test-orchestrator-10am"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(0 10 * * ? *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_lambda_test_orchestrator.arn
    role_arn = aws_iam_role.scheduler_role.arn
  }
}

# EventBridge Scheduler - EC2 Test Orchestrator at 10:00 AM (Daily)
resource "aws_scheduler_schedule" "ec2_test_orchestrator_10am" {
  name       = "client-ec2-test-orchestrator-10am"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(0 10 * * ? *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_ec2_test_orchestrator.arn
    role_arn = aws_iam_role.scheduler_role.arn

    # Pass domain name via input (optional, will use env var if not provided)
    input = jsonencode({
      domain = ""  # Empty string means use DOMAIN_NAME from environment variable
    })
  }
}

# EventBridge Scheduler - Trade Execution Lambda at 8:40 AM (Daily)
resource "aws_scheduler_schedule" "trade_execution_lambda_840am" {
  name       = "client-trade-execution-lambda-840am"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(40 8 * * ? *)"
  schedule_expression_timezone = "Asia/Calcutta"

  target {
    arn      = aws_lambda_function.client_trade_execution_lambda.arn
    role_arn = aws_iam_role.scheduler_role.arn
  }
}

