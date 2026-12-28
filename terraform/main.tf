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

resource "aws_security_group" "aws_security_group_lab" {
  name        = "lab_web_sg"
  description = "Allow HTTP in, all traffic out"
  vpc_id      = module.vpc.vpc_output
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
  subnet_id              = module.vpc.subnet_lab["a"]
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

module "vpc" {
  source   = "./modules/vpc"
  vpc_cidr = "10.0.0.0/16"
  subnet   = var.subnet
}