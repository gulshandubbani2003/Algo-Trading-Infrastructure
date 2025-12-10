# ============================================================================
# ALB, Target Groups, Launch Templates, and Auto Scaling Groups
# ============================================================================

# Find EC2 instances by Name tag (only running instances to avoid ASG duplicates)
data "aws_instances" "backend_node" {
  filter {
    name   = "tag:Name"
    values = ["tusta-backend-node-client"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
}

data "aws_instances" "ltp_2" {
  filter {
    name   = "tag:Name"
    values = ["tusta-ltp-2-client"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
}

data "aws_instances" "indicator_systems" {
  filter {
    name   = "tag:Name"
    values = ["indicator-systems-client"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
}

data "aws_instances" "position_manager" {
  filter {
    name   = "tag:Name"
    values = ["position-manager-microservice-client"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
}

# Get the first (most recent) instance from each list
data "aws_instance" "backend_node" {
  instance_id = length(data.aws_instances.backend_node.ids) > 0 ? data.aws_instances.backend_node.ids[0] : aws_instance.tusta_backend_node.id
}

data "aws_instance" "ltp_2" {
  instance_id = length(data.aws_instances.ltp_2.ids) > 0 ? data.aws_instances.ltp_2.ids[0] : aws_instance.tusta_ltp_2.id
}

data "aws_instance" "indicator_systems" {
  instance_id = length(data.aws_instances.indicator_systems.ids) > 0 ? data.aws_instances.indicator_systems.ids[0] : aws_instance.indicator_systems.id
}

data "aws_instance" "position_manager" {
  instance_id = length(data.aws_instances.position_manager.ids) > 0 ? data.aws_instances.position_manager.ids[0] : aws_instance.position_manager.id
}

# Note: VPC Endpoints (S3, ECR API, ECR DKR) are already created in vpc_endpoints.tf
# No need to create them here to avoid conflicts

# ============================================================================
# Launch Templates
# ============================================================================

# Backend Node Launch Template
resource "aws_launch_template" "backend_node" {
  name_prefix = "tusta-backend-node-client-lt-"
  
  image_id      = data.aws_instance.backend_node.ami
  instance_type = data.aws_instance.backend_node.instance_type
  key_name      = data.aws_instance.backend_node.key_name

  vpc_security_group_ids = [aws_security_group.ec2.id]

  user_data = base64encode(file("${path.module}/scripts/backend-imds.sh"))

  block_device_mappings {
    device_name = tolist(data.aws_instance.backend_node.root_block_device)[0].device_name
    ebs {
      volume_size = tolist(data.aws_instance.backend_node.root_block_device)[0].volume_size
      volume_type = tolist(data.aws_instance.backend_node.root_block_device)[0].volume_type
      encrypted   = true
    }
  }

  iam_instance_profile {
    name = data.aws_instance.backend_node.iam_instance_profile
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "tusta-backend-node-client"
      Environment = var.environment
      Service     = "backend"
    }
  }

  tags = {
    Name        = "tusta-backend-node-client-lt"
    Environment = var.environment
    Service     = "backend"
  }
}

# LTP 2 Launch Template
resource "aws_launch_template" "ltp_2" {
  name_prefix = "tusta-ltp-2-client-lt-"
  
  image_id      = data.aws_instance.ltp_2.ami
  instance_type = data.aws_instance.ltp_2.instance_type
  key_name      = data.aws_instance.ltp_2.key_name

  vpc_security_group_ids = [aws_security_group.ec2.id]

  user_data = base64encode(file("${path.module}/scripts/ltp-imds.sh"))

  block_device_mappings {
    device_name = tolist(data.aws_instance.ltp_2.root_block_device)[0].device_name
    ebs {
      volume_size = tolist(data.aws_instance.ltp_2.root_block_device)[0].volume_size
      volume_type = tolist(data.aws_instance.ltp_2.root_block_device)[0].volume_type
      encrypted   = true
    }
  }

  iam_instance_profile {
    name = data.aws_instance.ltp_2.iam_instance_profile
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "tusta-ltp-2-client"
      Environment = var.environment
      Service     = "ltp"
    }
  }

  tags = {
    Name        = "tusta-ltp-2-client-lt"
    Environment = var.environment
    Service     = "ltp"
  }
}

# Indicator Systems Launch Template (keep original user-data)
resource "aws_launch_template" "indicator_systems" {
  name_prefix = "indicator-systems-client-lt-"
  
  image_id      = data.aws_instance.indicator_systems.ami
  instance_type = data.aws_instance.indicator_systems.instance_type
  key_name      = data.aws_instance.indicator_systems.key_name

  vpc_security_group_ids = [aws_security_group.ec2.id]

  # Keep original user-data from instance (if available)
  user_data = data.aws_instance.indicator_systems.user_data_base64 != null && data.aws_instance.indicator_systems.user_data_base64 != "" ? data.aws_instance.indicator_systems.user_data_base64 : null

  block_device_mappings {
    device_name = tolist(data.aws_instance.indicator_systems.root_block_device)[0].device_name
    ebs {
      volume_size = tolist(data.aws_instance.indicator_systems.root_block_device)[0].volume_size
      volume_type = tolist(data.aws_instance.indicator_systems.root_block_device)[0].volume_type
      encrypted   = true
    }
  }

  iam_instance_profile {
    name = data.aws_instance.indicator_systems.iam_instance_profile
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "indicator-systems-client"
      Environment = var.environment
      Service     = "indicator"
    }
  }

  tags = {
    Name        = "indicator-systems-client-lt"
    Environment = var.environment
    Service     = "indicator"
  }
}

# Position Manager Launch Template (keep original user-data)
resource "aws_launch_template" "position_manager" {
  name_prefix = "position-manager-microservice-client-lt-"
  
  image_id      = data.aws_instance.position_manager.ami
  instance_type = data.aws_instance.position_manager.instance_type
  key_name      = data.aws_instance.position_manager.key_name

  vpc_security_group_ids = [aws_security_group.ec2.id]

  # Keep original user-data from instance (if available)
  user_data = data.aws_instance.position_manager.user_data_base64 != null && data.aws_instance.position_manager.user_data_base64 != "" ? data.aws_instance.position_manager.user_data_base64 : null

  block_device_mappings {
    device_name = tolist(data.aws_instance.position_manager.root_block_device)[0].device_name
    ebs {
      volume_size = tolist(data.aws_instance.position_manager.root_block_device)[0].volume_size
      volume_type = tolist(data.aws_instance.position_manager.root_block_device)[0].volume_type
      encrypted   = true
    }
  }

  iam_instance_profile {
    name = data.aws_instance.position_manager.iam_instance_profile
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "position-manager-microservice-client"
      Environment = var.environment
      Service     = "position-manager"
    }
  }

  tags = {
    Name        = "position-manager-microservice-client-lt"
    Environment = var.environment
    Service     = "position-manager"
  }
}

# ============================================================================
# Target Groups
# ============================================================================

# Backend Node Target Group
resource "aws_lb_target_group" "backend_node" {
  name     = "tusta-backend-node-client-tg"
  port     = 3000
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  protocol_version = "HTTP1"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/ping"
    protocol            = "HTTP"
    matcher             = "200"
  }

  tags = {
    Name        = "tusta-backend-node-client-tg"
    Environment = var.environment
    Service     = "backend"
  }
}

# LTP 2 Target Group
resource "aws_lb_target_group" "ltp_2" {
  name     = "tusta-ltp-2-client-tg"
  port     = 3000
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  protocol_version = "HTTP1"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
  }

  tags = {
    Name        = "tusta-ltp-2-client-tg"
    Environment = var.environment
    Service     = "ltp"
  }
}

# ============================================================================
# Application Load Balancer
# ============================================================================

resource "aws_lb" "backend_ltp" {
  name               = "tusta-backend-ltp-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.ec2.id]
  subnets            = [aws_subnet.public[0].id, aws_subnet.public[2].id]

  enable_deletion_protection = false

  tags = {
    Name        = "tusta-backend-ltp-alb"
    Environment = var.environment
  }
}

# ALB Listener
resource "aws_lb_listener" "backend_ltp" {
  load_balancer_arn = aws_lb.backend_ltp.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend_node.arn
  }
}

# ALB Listener Rule for /ws* -> LTP TG
resource "aws_lb_listener_rule" "ltp_ws" {
  listener_arn = aws_lb_listener.backend_ltp.arn
  priority     = 2

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ltp_2.arn
  }

  condition {
    path_pattern {
      values = ["/ws*"]
    }
  }
}

# ============================================================================
# Auto Scaling Groups
# ============================================================================

# Backend Node ASG
resource "aws_autoscaling_group" "backend_node" {
  name                = "tusta-backend-node-client-asg"
  vpc_zone_identifier = [aws_subnet.private[0].id, aws_subnet.private[2].id]
  target_group_arns   = [aws_lb_target_group.backend_node.arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300

  min_size         = 0
  max_size         = 1
  desired_capacity = 0

  launch_template {
    id      = aws_launch_template.backend_node.id
    version = "$Latest"
  }

  instance_maintenance_policy {
    min_healthy_percentage = 0
    max_healthy_percentage = 100
  }

  # Prioritize availability: Launch before terminating
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 100  # Keep 100% healthy during refresh (launch before terminate)
      instance_warmup        = 300
    }
  }

  tag {
    key                 = "Name"
    value               = "tusta-backend-node-client"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "backend"
    propagate_at_launch = true
  }
}

# LTP 2 ASG
resource "aws_autoscaling_group" "ltp_2" {
  name                = "tusta-ltp-2-client-asg"
  vpc_zone_identifier = [aws_subnet.private[0].id, aws_subnet.private[2].id]
  target_group_arns   = [aws_lb_target_group.ltp_2.arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300

  min_size         = 0
  max_size         = 1
  desired_capacity = 0

  launch_template {
    id      = aws_launch_template.ltp_2.id
    version = "$Latest"
  }

  instance_maintenance_policy {
    min_healthy_percentage = 0
    max_healthy_percentage = 100
  }

  # Prioritize availability: Launch before terminating
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 100  # Keep 100% healthy during refresh (launch before terminate)
      instance_warmup        = 300
    }
  }

  tag {
    key                 = "Name"
    value               = "tusta-ltp-2-client"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "ltp"
    propagate_at_launch = true
  }
}

# Indicator Systems ASG
resource "aws_autoscaling_group" "indicator_systems" {
  name                = "indicator-systems-client-asg"
  vpc_zone_identifier = [aws_subnet.private[0].id, aws_subnet.private[2].id]
  health_check_type   = "EC2"
  health_check_grace_period = 300

  min_size         = 0
  max_size         = 1
  desired_capacity = 0

  launch_template {
    id      = aws_launch_template.indicator_systems.id
    version = "$Latest"
  }

  instance_maintenance_policy {
    min_healthy_percentage = 0
    max_healthy_percentage = 100
  }

  # Mixed behavior: No policy (no instance_refresh block)

  tag {
    key                 = "Name"
    value               = "indicator-systems-client"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "indicator"
    propagate_at_launch = true
  }
}

# Position Manager ASG
resource "aws_autoscaling_group" "position_manager" {
  name                = "position-manager-microservice-client-asg"
  vpc_zone_identifier = [aws_subnet.private[0].id, aws_subnet.private[2].id]
  health_check_type   = "EC2"
  health_check_grace_period = 300

  min_size         = 0
  max_size         = 1
  desired_capacity = 0

  launch_template {
    id      = aws_launch_template.position_manager.id
    version = "$Latest"
  }

  instance_maintenance_policy {
    min_healthy_percentage = 0
    max_healthy_percentage = 100
  }

  # Mixed behavior: No policy (no instance_refresh block)

  tag {
    key                 = "Name"
    value               = "position-manager-microservice-client"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "position-manager"
    propagate_at_launch = true
  }
}

