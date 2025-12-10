# RDS PostgreSQL Instance
resource "aws_db_subnet_group" "main" {
  count      = var.enable_rds ? 1 : 0
  name       = "${var.vpc_name}-db-subnet-group"
  subnet_ids = aws_subnet.public[*].id

  tags = {
    Name        = "${var.vpc_name}-db-subnet-group"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Parameter Group for Logical Replication
resource "aws_db_parameter_group" "main" {
  count  = var.enable_rds ? 1 : 0
  family = "postgres15"
  name   = "${var.vpc_name}-postgres-params"

  parameter {
    name         = "rds.logical_replication"
    value        = "1"
    apply_method = "pending-reboot"
  }

  parameter {
    name         = "max_connections"
    value        = "200"
    apply_method = "pending-reboot"
  }

  parameter {
    name         = "shared_preload_libraries"
    value        = "pg_stat_statements"
    apply_method = "pending-reboot"
  }

  parameter {
    name         = "timezone"
    value        = "Asia/Kolkata"
    apply_method = "pending-reboot"
  }

  parameter {
    name         = "max_slot_wal_keep_size"
    value        = "1024"
    apply_method = "pending-reboot"
  }

  parameter {
    name         = "max_wal_size"
    value        = "2048"
    apply_method = "pending-reboot"
  }


  parameter {
    name         = "rds.force_ssl"
    value        = "0"
    apply_method = "pending-reboot"
  }

  tags = {
    Name        = "${var.vpc_name}-postgres-params"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_db_instance" "main" {
  count       = var.enable_rds ? 1 : 0
  identifier = "${var.vpc_name}-postgresql"

  engine         = "postgres"
  engine_version = "15.15"
  instance_class = var.db_instance_class

  allocated_storage     = 30
  max_allocated_storage = 100

  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  vpc_security_group_ids = [aws_security_group.rds.id]
  db_subnet_group_name   = aws_db_subnet_group.main[0].name
  parameter_group_name   = aws_db_parameter_group.main[0].name

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  skip_final_snapshot       = true
  final_snapshot_identifier = "${var.vpc_name}-final-snapshot"

  deletion_protection = false
  publicly_accessible = true

  # Auto scaling
  auto_minor_version_upgrade = true

  tags = {
    Name        = "${var.vpc_name}-postgresql"
    Environment = var.environment
    Service     = "database"
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes = [
      password
    ]
  }
}

# Database import functionality removed - import manually if needed