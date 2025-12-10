# SQS Queues for Lambda Event Sources
# SQS Queues for Lambda Event Sources

locals {
  # Keys are Lambda function names; values are SQS queue names
  sqs_queues = {
    "client-logs-manager"        = "client-logs-queue"
    # "client-order-execution"     = "client-OrderQueue"  # COMMENTED OUT - not needed
    "client-prompt-lambda"       = "client-prompt-queue"
    "client-condition-validator" = "client-validate-conditions"
    "client-backtesting-lambda"  = "client-backtest-queue"
  }
}

resource "aws_sqs_queue" "lambda_queues" {
  for_each = local.sqs_queues

  name                       = each.value
  message_retention_seconds  = 345600 # 4 days
  visibility_timeout_seconds = 300

  tags = {
    Name        = each.value
    Environment = var.environment
  }
}