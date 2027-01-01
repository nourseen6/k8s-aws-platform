output "region" {
  description = "AWS region."
  value       = var.region
}

output "cluster_name" {
  description = "EKS cluster name, for aws eks update-kubeconfig."
  value       = module.eks.cluster_name
}

output "vpc_id" {
  description = "VPC ID, for the AWS Load Balancer Controller."
  value       = module.vpc.vpc_id
}

output "database_host" {
  description = "RDS host name, for postgres.externalHost in the Helm chart."
  value       = aws_db_instance.postgres.address
}

output "database_secret_arn" {
  description = "Secrets Manager secret that holds the database password."
  value       = aws_db_instance.postgres.master_user_secret[0].secret_arn
}
