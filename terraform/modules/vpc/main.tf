resource "aws_vpc" "aws_vpc_lab" {
  cidr_block = var.vpc_cidr
  tags = {
    Name = "lab-vpc-v2"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_subnet" "aws_subnet_lab" {
  for_each                = var.subnet
  vpc_id                  = aws_vpc.aws_vpc_lab.id
  cidr_block              = each.value.cidr
  availability_zone       = data.aws_availability_zones.available.names[each.value.az_index]
  map_public_ip_on_launch = true

  tags = {
    Name = "subnet-${each.key}"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.aws_vpc_lab.id
  tags = {
    Name = "gw"
  }
}

resource "aws_route_table" "aws_route_table_lab" {
  vpc_id = aws_vpc.aws_vpc_lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
  tags = {
    Name = "lab-public-rt"
  }
}

resource "aws_route_table_association" "aws_route_table_association_lab" {
  for_each       = aws_subnet.aws_subnet_lab
  subnet_id      = each.value.id
  route_table_id = aws_route_table.aws_route_table_lab.id
}

