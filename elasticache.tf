// ElastiCache (Redis) in existing VPC (COMMENTED OUT - not needed)

// Subnet group using private subnets (COMMENTED OUT)
// resource "aws_elasticache_subnet_group" "redis" {
//   name       = "${var.vpc_name}-redis-subnets"
//   subnet_ids = aws_subnet.private[*].id

//   tags = {
//     Name        = "${var.vpc_name}-redis-subnets"
//     Environment = var.environment
//   }
// }

// Security group for Redis - allow 6379 from EC2 and Lambda security groups (COMMENTED OUT)
// resource "aws_security_group" "redis" {
//   name        = "${var.vpc_name}-redis-sg"
//   description = "Security group for ElastiCache Redis"
//   vpc_id      = aws_vpc.main.id

//   ingress {
//     description     = "Redis from EC2"
//     from_port       = 6379
//     to_port         = 6379
//     protocol        = "tcp"
//     security_groups = [aws_security_group.ec2.id]
//   }

//   ingress {
//     description     = "Redis from Lambda"
//     from_port       = 6379
//     to_port         = 6379
//     protocol        = "tcp"
//     security_groups = [aws_security_group.lambda.id]
//   }

//   egress {
//     from_port   = 0
//     to_port     = 0
//     protocol    = "-1"
//     cidr_blocks = ["0.0.0.0/0"]
//   }

//   tags = {
//     Name        = "${var.vpc_name}-redis-sg"
//     Environment = var.environment
//   }
// }

// Redis replication group (cluster mode disabled, Redis 7.1) (COMMENTED OUT)
// resource "aws_elasticache_replication_group" "redis" {
//   replication_group_id          = var.redis_name
//   description                   = var.redis_description

//   engine                        = "redis"
//   engine_version                = "7.1"
//   parameter_group_name          = "default.redis7"

//   node_type                     = "cache.t3.medium"
//   num_node_groups               = 1
//   replicas_per_node_group       = var.redis_replicas

//   subnet_group_name             = aws_elasticache_subnet_group.redis.name
//   security_group_ids            = [aws_security_group.redis.id]

//   at_rest_encryption_enabled    = true
//   transit_encryption_enabled    = true

//   automatic_failover_enabled    = var.redis_replicas > 0 ? true : false
//   multi_az_enabled              = var.redis_replicas > 0 ? true : false

//   port                          = 6379

//   maintenance_window            = "sun:05:00-sun:06:00"

//   tags = {
//     Name        = var.redis_name
//     Environment = var.environment
//     Service     = "redis"
//   }
// }
