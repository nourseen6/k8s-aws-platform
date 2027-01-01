variable "name" {
  description = "Name of the cluster, and prefix for everything else."
  type        = string
  default     = "k8s-aws-platform"
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-north-1"
}

variable "admin_cidrs" {
  description = "IP ranges allowed to reach the Kubernetes API (your own IP as x.x.x.x/32)."
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && alltrue([for c in var.admin_cidrs : can(cidrhost(c, 0))])
    error_message = "admin_cidrs needs at least one valid CIDR, for example 203.0.113.10/32."
  }

  validation {
    condition     = alltrue([for c in var.admin_cidrs : !endswith(c, "/0")])
    error_message = "admin_cidrs must not open the Kubernetes API to the whole internet."
  }
}

variable "vpc_cidr" {
  description = "IP range of the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "kubernetes_version" {
  description = "EKS version. Keep it in standard support: extended support costs 6x more per hour."
  type        = string
  default     = "1.36"
}

variable "node_instance_types" {
  description = "EC2 types for the worker nodes."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_count" {
  description = "Number of worker nodes at creation (between 1 and 3)."
  type        = number
  default     = 2

  validation {
    condition     = var.node_count >= 1 && var.node_count <= 3
    error_message = "node_count must be between 1 and 3."
  }
}

variable "db_instance_class" {
  description = "RDS instance size."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_engine_version" {
  description = "PostgreSQL major version, the same one the local cluster runs."
  type        = string
  default     = "18"
}
