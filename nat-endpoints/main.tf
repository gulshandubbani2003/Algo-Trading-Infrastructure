terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

# Data source to get existing VPC
data "aws_vpc" "main" {
  filter {
    name   = "tag:Name"
    values = ["tusta-vpc"]
  }
}

# Data source to get public subnet 1 (for NAT Gateway)
data "aws_subnet" "public_1" {
  filter {
    name   = "tag:Name"
    values = ["tusta-vpc-public-1"]
  }
}

# Data source to get private subnet 1 (for VPC endpoints)
data "aws_subnet" "private_1" {
  filter {
    name   = "tag:Name"
    values = ["tusta-vpc-private-1"]
  }
  
  filter {
    name   = "availability-zone"
    values = ["ap-south-1a"]
  }
}

# Data source to get all private subnets
data "aws_subnets" "private" {
  filter {
    name   = "tag:Name"
    values = ["tusta-vpc-private-1", "tusta-vpc-private-2", "tusta-vpc-private-3"]
  }
}

# Data source to get EC2 security group
data "aws_security_group" "ec2" {
  name   = "tusta-vpc-ec2-sg"
  vpc_id = data.aws_vpc.main.id
}

