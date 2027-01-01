# PostgreSQL outside the cluster, replacing the postgres StatefulSet used locally.

resource "aws_security_group" "database" {
  name        = "${var.name}-database"
  description = "PostgreSQL, reachable only from the EKS nodes"
  vpc_id      = module.vpc.vpc_id
}

# The source is a security group, not an IP range: only the EKS nodes match,
# even when they are replaced and get new IPs. There is no egress rule.
resource "aws_vpc_security_group_ingress_rule" "database_from_nodes" {
  security_group_id            = aws_security_group.database.id
  description                  = "PostgreSQL from the EKS nodes"
  referenced_security_group_id = module.eks.node_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_db_instance" "postgres" {
  identifier = var.name

  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "shortener"
  username = "shortener"
  # RDS generates the password and keeps it in AWS Secrets Manager, so it is
  # never in the code or in the Terraform state.
  manage_master_user_password = true

  db_subnet_group_name   = module.vpc.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  auto_minor_version_upgrade = true
  backup_retention_period    = 1

  # This environment is destroyed after every session. In production:
  # multi_az = true, deletion_protection = true, and a final snapshot.
  multi_az            = false
  deletion_protection = false
  skip_final_snapshot = true
  apply_immediately   = true
}
