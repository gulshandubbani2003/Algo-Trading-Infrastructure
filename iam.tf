# EC2 IAM Role and Instance Profile for pulling images from ECR

resource "aws_iam_role" "ec2_ecr_role" {
  name = "${var.vpc_name}-ec2-ecr-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "ec2.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-ec2-ecr-role"
    Environment = var.environment
  }
}

resource "aws_iam_instance_profile" "ec2_ecr_profile" {
  name = "${var.vpc_name}-ec2-ecr-profile"
  role = aws_iam_role.ec2_ecr_role.name
}

# Attach AWS managed policy for ECR read-only access
resource "aws_iam_role_policy_attachment" "ec2_ecr_readonly" {
  role       = aws_iam_role.ec2_ecr_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_core" {
  role       = aws_iam_role.ec2_ecr_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# RDS Monitoring Role
resource "aws_iam_role" "rds_monitoring_role" {
  count = var.enable_rds ? 1 : 0
  name  = "${var.vpc_name}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name        = "${var.vpc_name}-rds-monitoring-role"
    Environment = var.environment
  }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring_policy" {
  count      = var.enable_rds ? 1 : 0
  role       = aws_iam_role.rds_monitoring_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}