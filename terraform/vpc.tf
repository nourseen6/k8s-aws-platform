data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  # EKS and RDS both need subnets in at least two availability zones.
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = var.name
  cidr = var.vpc_cidr
  azs  = local.azs

  # Public: load balancer and NAT gateway. Private: nodes and pods.
  # Database: no route to the internet in either direction.
  public_subnets   = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnets  = [for i in range(2) : cidrsubnet(var.vpc_cidr, 4, i + 1)]
  database_subnets = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, i + 200)]

  create_database_subnet_route_table = true

  # Private nodes download images through NAT. One gateway instead of one per
  # zone: cheaper, but if its zone fails, nodes in both zones lose internet.
  enable_nat_gateway = true
  single_nat_gateway = true

  # The AWS Load Balancer Controller finds subnets by these tags.
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }
}
