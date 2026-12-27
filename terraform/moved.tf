moved {
  from = aws_vpc.aws_vpc_lab
  to   = module.vpc.aws_vpc.aws_vpc_lab
}
moved {
  from = aws_route_table_association.aws_route_table_association_lab
  to   = module.vpc.aws_route_table_association.aws_route_table_association_lab
}

moved {
  from = aws_route_table.aws_route_table_lab
  to   = module.vpc.aws_route_table.aws_route_table_lab
}

moved {
  from = aws_internet_gateway.gw
  to   = module.vpc.aws_internet_gateway.gw
}

moved {
  from = aws_subnet.aws_subnet_lab
  to   = module.vpc.aws_subnet.aws_subnet_lab
}
