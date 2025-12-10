variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "ap-south-1"
}

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
  default     = "tusta-vpc"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t4g.medium"
}

variable "debezium_instance_type" {
  description = "EC2 instance type for Debezium"
  type        = string
  default     = "t4g.medium"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.medium"
}

variable "key_name" {
  description = "Name of the SSH key pair"
  type        = string
  default     = "client"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  default     = "admin"
}

variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "tusta_db"
}

variable "enable_rds" {
  description = "Whether to create RDS resources"
  type        = bool
  default     = false
}

variable "ecr_repository_url" {
  description = "ECR repository URL for Lambda functions"
  type        = string
  default     = ""
}

# Redis variables (COMMENTED OUT - not needed)
# variable "redis_name" {
#   description = "Replication group ID (name) for Redis"
#   type        = string
#   default     = "tusta-redis"
# }

# variable "redis_description" {
#   description = "Description for the Redis replication group"
#   type        = string
#   default     = "Easy created dev cluster"
# }

# variable "redis_node_type" {
#   description = "Node type for ElastiCache Redis"
#   type        = string
#   default     = "cache.t4g.micro"
# }

# enable_db_import variable removed - database import functionality removed 

# variable "redis_replicas" {
#   description = "Number of Redis replicas (0-5) for cluster mode disabled"
#   type        = number
#   default     = 0
# }
