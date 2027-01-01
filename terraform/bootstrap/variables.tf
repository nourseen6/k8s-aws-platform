variable "region" {
  description = "AWS region for the state bucket."
  type        = string
  default     = "eu-north-1"
}

variable "alert_email" {
  description = "Address that receives the budget alerts. Set it in terraform.tfvars, which Git ignores."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly budget in US dollars."
  type        = string
  default     = "10"
}
