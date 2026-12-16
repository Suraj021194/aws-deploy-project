terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
  backend "s3" {
    bucket       = "suraj-tfstate-bucket"
    key          = "aws-deploy-project/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

resource "aws_vpc" "aws_vpc_lab" {
  cidr_block = "10.0.0.0/16"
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

resource "aws_security_group" "aws_security_group_lab" {
  name        = "lab_web_sg"
  description = "Allow HTTP in, all traffic out"
  vpc_id      = aws_vpc.aws_vpc_lab.id
  tags = {
    Name = "aws_security_group_block_lab"
  }
}

resource "aws_vpc_security_group_egress_rule" "allow_all_out" {
  security_group_id = aws_security_group.aws_security_group_lab.id

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "allow_http_in" {
  security_group_id = aws_security_group.aws_security_group_lab.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  ip_protocol = "tcp"
  to_port     = 80
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_instance" "aws_EC2_instance" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.aws_subnet_lab["a"].id
  vpc_security_group_ids = [aws_security_group.aws_security_group_lab.id]

  tags = {
    Name = "lab-web-server"
  }
  user_data = <<-EOF
   #!/bin/bash
   set -e
   sudo apt-get update
   sudo apt-get install nginx -y
   sudo systemctl start nginx

EOF
}

output "output_value" {
  value = aws_instance.aws_EC2_instance.public_ip
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

