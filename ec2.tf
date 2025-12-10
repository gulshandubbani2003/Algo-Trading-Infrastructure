# EC2 Instances
# EC2 Instances

resource "aws_instance" "tusta_websocket" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/tusta_websocket.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "tusta-websocket-client"
    Environment = var.environment
    Service     = "websocket"
  }
}

# 2. Debezium - ENABLED
resource "aws_instance" "debezium" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.debezium_instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.public[0].id
  user_data              = file("${path.module}/scripts/debezium.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "debezium-client"
    Environment = var.environment
    Service     = "debezium"
  }
}

resource "aws_instance" "tusta_backend_node" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/tusta_backend_node.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "tusta-backend-node-client"
    Environment = var.environment
    Service     = "backend"
  }
}

resource "aws_instance" "indicator_systems" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/indicator_systems.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "indicator-systems-client"
    Environment = var.environment
    Service     = "indicator"
  }
}

# 5. System Monitoring
resource "aws_instance" "system_monitering" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/system_monitering.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "system-monitering-client"
    Environment = var.environment
    Service     = "system-monitoring"
  }
}

resource "aws_instance" "tusta_ltp_2" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.public[0].id
  user_data              = file("${path.module}/scripts/tusta_ltp_2.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "tusta-ltp-2-client"
    Environment = var.environment
    Service     = "ltp"
  }
}

resource "aws_instance" "order_execution_1" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/order_execution_1.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "order-execution-1-client"
    Environment = var.environment
    Service     = "order-execution"
  }
}

resource "aws_instance" "order_execution_2" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/order_execution_2.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "order-execution-2-client"
    Environment = var.environment
    Service     = "order-execution"
  }
}

resource "aws_instance" "position_manager" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.private[0].id
  user_data              = file("${path.module}/scripts/position_manager.sh")
  iam_instance_profile   = aws_iam_instance_profile.ec2_ecr_profile.name
  associate_public_ip_address = false

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "position-manager-microservice-client"
    Environment = var.environment
    Service     = "position-manager"
  }
}

# 8. Redis Server
resource "aws_instance" "redis" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "c6g.medium"
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ec2.id]
  subnet_id              = aws_subnet.public[0].id
  user_data              = file("${path.module}/scripts/redis.sh")
  associate_public_ip_address = true

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name        = "redis-client"
    Environment = var.environment
    Service     = "redis"
  }
}
