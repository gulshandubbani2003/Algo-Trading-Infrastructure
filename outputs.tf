# Outputs

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

# Private subnet IDs (COMMENTED OUT - not needed without NAT)
# output "private_subnet_ids" {
#   description = "IDs of the private subnets"
#   value       = aws_subnet.private[*].id
# }

output "ec2_instances" {
  description = "EC2 instance details"
  value = {
    tusta_websocket = {
      id         = aws_instance.tusta_websocket.id
      private_ip = aws_instance.tusta_websocket.private_ip
      public_ip  = aws_instance.tusta_websocket.public_ip
    }
    debezium = {
      id         = aws_instance.debezium.id
      private_ip = aws_instance.debezium.private_ip
      public_ip  = aws_instance.debezium.public_ip
    }
    tusta_backend_node = {
      id         = aws_instance.tusta_backend_node.id
      private_ip = aws_instance.tusta_backend_node.private_ip
      public_ip  = aws_instance.tusta_backend_node.public_ip
    }
    indicator_systems = {
      id         = aws_instance.indicator_systems.id
      private_ip = aws_instance.indicator_systems.private_ip
      public_ip  = aws_instance.indicator_systems.public_ip
    }
    system_monitering = {
      id         = aws_instance.system_monitering.id
      private_ip = aws_instance.system_monitering.private_ip
      public_ip  = aws_instance.system_monitering.public_ip
    }
    tusta_ltp_2 = {
      id         = aws_instance.tusta_ltp_2.id
      private_ip = aws_instance.tusta_ltp_2.private_ip
      public_ip  = aws_instance.tusta_ltp_2.public_ip
    }
    order_execution_1 = {
      id         = aws_instance.order_execution_1.id
      private_ip = aws_instance.order_execution_1.private_ip
      public_ip  = aws_instance.order_execution_1.public_ip
    }
    order_execution_2 = {
      id         = aws_instance.order_execution_2.id
      private_ip = aws_instance.order_execution_2.private_ip
      public_ip  = aws_instance.order_execution_2.public_ip
    }
    position_manager = {
      id         = aws_instance.position_manager.id
      private_ip = aws_instance.position_manager.private_ip
      public_ip  = aws_instance.position_manager.public_ip
    }
    redis = {
      id          = aws_instance.redis.id
      private_ip  = aws_instance.redis.private_ip
      public_ip   = aws_instance.redis.public_ip
      private_dns = aws_instance.redis.private_dns
    }
  }
}

output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = var.enable_rds ? aws_db_instance.main[0].endpoint : null
}

output "rds_identifier" {
  description = "RDS instance identifier"
  value       = var.enable_rds ? aws_db_instance.main[0].identifier : null
}

output "database_import_status" {
  description = "Database import completion status"
  value       = var.enable_rds ? "Database import completed successfully" : "RDS not enabled"
}

output "security_group_ids" {
  description = "Security group IDs"
  value = {
    ec2    = aws_security_group.ec2.id
    rds    = aws_security_group.rds.id
    lambda = aws_security_group.lambda.id
    # redis  = aws_security_group.redis.id  # COMMENTED OUT - not needed
  }
}

output "lambda_functions" {
  description = "Lambda function details"
  value = {
    client_ec2_scheduler_controller = {
      name         = aws_lambda_function.client_ec2_scheduler_controller.function_name
      arn          = aws_lambda_function.client_ec2_scheduler_controller.arn
      memory_size  = aws_lambda_function.client_ec2_scheduler_controller.memory_size
      timeout      = aws_lambda_function.client_ec2_scheduler_controller.timeout
    }
    # client_order_execution = {  # COMMENTED OUT - not needed
    #   name         = aws_lambda_function.client_order_execution.function_name
    #   arn          = aws_lambda_function.client_order_execution.arn
    #   memory_size  = aws_lambda_function.client_order_execution.memory_size
    #   timeout      = aws_lambda_function.client_order_execution.timeout
    # }
    client_backtesting = {
      name         = aws_lambda_function.client_backtesting.function_name
      arn          = aws_lambda_function.client_backtesting.arn
      memory_size  = aws_lambda_function.client_backtesting.memory_size
      timeout      = aws_lambda_function.client_backtesting.timeout
    }
    client_prompt = {
      name         = aws_lambda_function.client_prompt.function_name
      arn          = aws_lambda_function.client_prompt.arn
      memory_size  = aws_lambda_function.client_prompt.memory_size
      timeout      = aws_lambda_function.client_prompt.timeout
    }
    client_logs_manager = {
      name         = aws_lambda_function.client_logs_manager.function_name
      arn          = aws_lambda_function.client_logs_manager.arn
      memory_size  = aws_lambda_function.client_logs_manager.memory_size
      timeout      = aws_lambda_function.client_logs_manager.timeout
    }
    client_condition_validator = {
      name         = aws_lambda_function.client_condition_validator.function_name
      arn          = aws_lambda_function.client_condition_validator.arn
      memory_size  = aws_lambda_function.client_condition_validator.memory_size
      timeout      = aws_lambda_function.client_condition_validator.timeout
    }
    client_trade_execution_lambda = {
      name         = aws_lambda_function.client_trade_execution_lambda.function_name
      arn          = aws_lambda_function.client_trade_execution_lambda.arn
      memory_size  = aws_lambda_function.client_trade_execution_lambda.memory_size
      timeout      = aws_lambda_function.client_trade_execution_lambda.timeout
    }
    cronjob = {
      name         = aws_lambda_function.cronjob.function_name
      arn          = aws_lambda_function.cronjob.arn
      memory_size  = aws_lambda_function.cronjob.memory_size
      timeout      = aws_lambda_function.cronjob.timeout
    }
  }
}

/*
output "cloudwatch_rules" {
  description = "CloudWatch Event Rules"
  value = {
    market_hours = aws_cloudwatch_event_rule.market_hours.arn
    off_hours    = aws_cloudwatch_event_rule.off_hours.arn
  }
}
*/

# No explicit S3 outputs present to comment.

# Redis endpoints (COMMENTED OUT - not needed)
# output "redis_endpoints" {
#   description = "ElastiCache Redis endpoints"
#   value = {
#     primary_endpoint_address = aws_elasticache_replication_group.redis.primary_endpoint_address
#     reader_endpoint_address  = aws_elasticache_replication_group.redis.reader_endpoint_address
#     port                     = aws_elasticache_replication_group.redis.port
#   }
# }

# output "redis_security_group_id" {
#   description = "Security group ID for Redis"
#   value       = aws_security_group.redis.id
# }

output "ecr_repositories" {
  description = "ECR repository URLs"
  value = {
    lambda_repos = {
      for k, v in aws_ecr_repository.lambda_repos : k => v.repository_url
    }
    ec2_service_repos = {
      for k, v in aws_ecr_repository.ec2_service_repos : k => v.repository_url
    }
  }
}

output "sqs_queues" {
  description = "SQS queue URLs"
  value = {
    for k, v in aws_sqs_queue.lambda_queues : k => v.url
  }
}

output "s3_buckets" {
  description = "S3 bucket names"
  value = {
    for k, v in aws_s3_bucket.client : k => v.bucket
  }
}

# ALB outputs
output "alb_arn" {
  description = "Application Load Balancer ARN"
  value       = aws_lb.backend_ltp.arn
}

output "alb_dns" {
  description = "Application Load Balancer DNS name"
  value       = aws_lb.backend_ltp.dns_name
}

output "alb_name" {
  description = "Application Load Balancer name"
  value       = aws_lb.backend_ltp.name
}

output "target_groups" {
  description = "Target Group ARNs"
  value = {
    backend_node = aws_lb_target_group.backend_node.arn
    ltp_2        = aws_lb_target_group.ltp_2.arn
  }
}

output "auto_scaling_groups" {
  description = "Auto Scaling Group names"
  value = {
    backend_node      = aws_autoscaling_group.backend_node.name
    ltp_2             = aws_autoscaling_group.ltp_2.name
    indicator_systems = aws_autoscaling_group.indicator_systems.name
    position_manager  = aws_autoscaling_group.position_manager.name
  }
}

# Note: VPC Endpoints are already output in vpc_endpoints.tf (if needed)
