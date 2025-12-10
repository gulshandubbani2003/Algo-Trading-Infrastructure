# Elastic IP for NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "apt-nat-eip"
  }

  depends_on = [data.aws_vpc.main]
}

# NAT Gateway
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_subnet.public_1.id

  tags = {
    Name = "apt-nat"
  }

  depends_on = [aws_eip.nat]
}

# Create private route table for NAT
resource "aws_route_table" "private" {
  vpc_id = data.aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "tusta-vpc-private-rt"
  }

  depends_on = [aws_nat_gateway.main]
}

# Associate private subnets with private route table
resource "aws_route_table_association" "private" {
  count          = 3
  subnet_id      = tolist(data.aws_subnets.private.ids)[count.index]
  route_table_id = aws_route_table.private.id
}

