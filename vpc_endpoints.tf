# VPC Endpoints & Private Connectivity

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "${var.vpc_name}-s3-endpoint"
  }
}

locals {
  interface_endpoints = {
    ssm          = "com.amazonaws.${var.aws_region}.ssm"
    ssmmessages  = "com.amazonaws.${var.aws_region}.ssmmessages"
    ec2messages  = "com.amazonaws.${var.aws_region}.ec2messages"
    logs         = "com.amazonaws.${var.aws_region}.logs"
    ecr_api      = "com.amazonaws.${var.aws_region}.ecr.api"
    ecr_dkr      = "com.amazonaws.${var.aws_region}.ecr.dkr"
    kms          = "com.amazonaws.${var.aws_region}.kms"
  }
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = aws_vpc.main.id
  service_name        = each.value
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private[0].id]
  security_group_ids  = [aws_security_group.ec2.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.vpc_name}-${each.key}-endpoint"
  }
}

