# S3 Gateway Endpoint
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = data.aws_vpc.main.id
  service_name      = "com.amazonaws.ap-south-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "tusta-vpc-s3-endpoint"
  }
}

# SSM Interface Endpoint
resource "aws_vpc_endpoint" "ssm" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-ssm-endpoint"
  }
}

# EC2 Messages Interface Endpoint
resource "aws_vpc_endpoint" "ec2messages" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-ec2messages-endpoint"
  }
}

# SSM Messages Interface Endpoint
resource "aws_vpc_endpoint" "ssmmessages" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-ssmmessages-endpoint"
  }
}

# CloudWatch Logs Interface Endpoint
resource "aws_vpc_endpoint" "logs" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.logs"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-logs-endpoint"
  }
}

# ECR API Interface Endpoint
resource "aws_vpc_endpoint" "ecr_api" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.ecr.api"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-ecr-api-endpoint"
  }
}

# ECR DKR Interface Endpoint
resource "aws_vpc_endpoint" "ecr_dkr" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.ecr.dkr"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-ecr-dkr-endpoint"
  }
}

# KMS Interface Endpoint
resource "aws_vpc_endpoint" "kms" {
  vpc_id              = data.aws_vpc.main.id
  service_name        = "com.amazonaws.ap-south-1.kms"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [data.aws_subnet.private_1.id]
  security_group_ids  = [data.aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "tusta-vpc-kms-endpoint"
  }
}

