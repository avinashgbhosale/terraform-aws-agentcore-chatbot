mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_resource "aws_kms_key" {
    override_during = plan
    defaults        = { arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012" }
  }

  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }

  mock_data "aws_partition" {
    defaults = { partition = "aws", dns_suffix = "amazonaws.com" }
  }

  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

mock_provider "archive" {}

run "bootstrap" {
  command = plan

  assert {
    condition     = output.runtime_arn == null && output.endpoint_name == null
    error_message = "Bootstrap must not create a runtime or endpoint before ECR has an image."
  }

  assert {
    condition     = aws_secretsmanager_secret.nvidia.kms_key_id == aws_kms_key.example.arn
    error_message = "The NVIDIA secret must be encrypted with the example KMS key."
  }
}

run "deploy" {
  command = plan

  variables {
    image_reference = ":test"
  }

  assert {
    condition     = output.endpoint_name == "live"
    error_message = "Image deployment must set up the named runtime endpoint."
  }

  assert {
    condition     = aws_lambda_function.tool.reserved_concurrent_executions == 5
    error_message = "The example tool must have its own concurrency limit."
  }
}
