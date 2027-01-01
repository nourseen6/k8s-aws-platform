# Plans the whole configuration against a mocked AWS provider:
# no account, no credentials, no cost.   terraform test

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:user/test"
    }
  }

  mock_data "aws_iam_session_context" {
    defaults = {
      issuer_arn = "arn:aws:iam::123456789012:user/test"
    }
  }
}

variables {
  admin_cidrs = ["203.0.113.10/32"]
}

run "database_is_private" {
  command = plan

  assert {
    condition     = aws_db_instance.postgres.publicly_accessible == false
    error_message = "The database must not have a public IP."
  }

  assert {
    condition     = aws_db_instance.postgres.storage_encrypted && aws_db_instance.postgres.manage_master_user_password
    error_message = "The database must be encrypted, with its password managed by AWS."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.database_from_nodes.cidr_ipv4 == null && aws_vpc_security_group_ingress_rule.database_from_nodes.from_port == 5432 && aws_vpc_security_group_ingress_rule.database_from_nodes.to_port == 5432
    error_message = "Only port 5432 may be open, and only to a security group."
  }
}

run "network_has_two_zones_and_one_nat" {
  command = plan

  assert {
    condition     = length(module.vpc.azs) == 2 && length(module.vpc.natgw_ids) == 1
    error_message = "Expected two availability zones and a single NAT gateway."
  }
}

run "rejects_kubernetes_api_open_to_the_world" {
  command = plan

  variables {
    admin_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.admin_cidrs]
}

run "rejects_invalid_cidr" {
  command = plan

  variables {
    admin_cidrs = ["my-ip"]
  }

  expect_failures = [var.admin_cidrs]
}
