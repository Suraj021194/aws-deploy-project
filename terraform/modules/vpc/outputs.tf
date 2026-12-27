output "vpc_output" {
  value = aws_vpc.aws_vpc_lab.id
}

output "subnet_lab" {
  value = { for key, subnet in aws_subnet.aws_subnet_lab : key => subnet.id }
}