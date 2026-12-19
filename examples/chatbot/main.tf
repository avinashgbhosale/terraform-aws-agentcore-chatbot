provider "aws" {
  region = var.aws_region
}

data "aws_partition" "current" {}
data "aws_caller_identity" "current" {}

locals {
  runtime_name = replace(var.name, "-", "_")
  function     = "${var.name}-text-tool"
  tags         = merge(var.tags, { Application = var.name, ManagedBy = "Terraform" })
}

data "aws_iam_policy_document" "example_key" {
  #checkov:skip=CKV_AWS_356:KMS key policies require Resource "*" to mean this key.
  #checkov:skip=CKV_AWS_111:Account-root delegation enables separately scoped IAM policies for this key.
  #checkov:skip=CKV_AWS_109:Account-root delegation preserves administration of this key; the service grant is log-group scoped.
  statement {
    sid       = "EnableAccountIAMPolicies"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "EncryptToolLogs"
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:DescribeKey"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${var.aws_region}.${data.aws_partition.current.dns_suffix}"]
    }

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${data.aws_partition.current.partition}:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${local.function}"]
    }
  }
}

resource "aws_kms_key" "example" {
  description             = "Encrypts the chatbot secret and sample tool logs"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.example_key.json
  tags                    = local.tags
}

module "sessions" {
  source = "../../modules/dynamodb-table"

  name                        = "${var.name}-sessions"
  partition_key               = "session_id"
  key_types                   = { session_id = "S" }
  ttl_attribute               = "expires_at"
  deletion_protection_enabled = var.deletion_protection_enabled
  tags                        = local.tags
}

module "history" {
  source = "../../modules/dynamodb-table"

  name                        = "${var.name}-history"
  partition_key               = "session_id"
  key_types                   = { session_id = "S" }
  ttl_attribute               = "expires_at"
  deletion_protection_enabled = var.deletion_protection_enabled
  tags                        = local.tags
}

resource "aws_secretsmanager_secret" "nvidia" {
  #checkov:skip=CKV2_AWS_57:NVIDIA issues the API key externally; rotate AWSCURRENT out of band.
  name                    = "${var.name}/nvidia-api-key"
  description             = "NVIDIA API key; its value is managed outside Terraform."
  kms_key_id              = aws_kms_key.example.arn
  recovery_window_in_days = 30
  tags                    = local.tags
}

module "runtime" {
  source = "../../modules/agentcore-runtime"

  name                 = local.runtime_name
  repository_name      = var.name
  create_repository    = true
  image_reference      = var.image_reference
  permissions_boundary = var.permissions_boundary
  tags                 = local.tags

  environment_variables = {
    CHAT_HISTORY_TABLE  = module.history.name
    CHAT_SESSIONS_TABLE = module.sessions.name
    NVIDIA_API_KEY_ARN  = aws_secretsmanager_secret.nvidia.arn
    NVIDIA_MODEL        = var.nvidia_model
    SESSION_TTL_DAYS    = tostring(var.session_ttl_days)
  }

  dynamodb_access = {
    history  = { actions = ["dynamodb:GetItem", "dynamodb:PutItem"], resource_arns = [module.history.arn] }
    sessions = { actions = ["dynamodb:UpdateItem"], resource_arns = [module.sessions.arn] }
  }
  secret_arns         = [aws_secretsmanager_secret.nvidia.arn]
  secret_kms_key_arns = [aws_kms_key.example.arn]
}

resource "aws_cloudwatch_log_group" "tool" {
  name              = "/aws/lambda/${local.function}"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.example.arn
  tags              = local.tags
}

data "aws_iam_policy_document" "tool" {
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.tool.arn}:log-stream:*"]
  }
}

module "tool_role" {
  source = "../../modules/iam-role"

  name                 = local.function
  service_principal    = "lambda.amazonaws.com"
  permissions_boundary = var.permissions_boundary
  policy_json          = data.aws_iam_policy_document.tool.json
  tags                 = local.tags
}

data "archive_file" "tool" {
  type             = "zip"
  source_file      = "${path.module}/tool.py"
  output_path      = "${path.module}/.terraform/text-tool.zip"
  output_file_mode = "0644"
}

resource "aws_lambda_function" "tool" {
  #checkov:skip=CKV_AWS_50:Sample stateless tool uses CloudWatch logging, not X-Ray.
  #checkov:skip=CKV_AWS_117:This pure function accesses no network or private resources.
  #checkov:skip=CKV_AWS_116:Gateway calls the tool synchronously; asynchronous DLQs do not apply.
  #checkov:skip=CKV_AWS_272:Example archives local source; production can supply signed functions.
  function_name                  = local.function
  role                           = module.tool_role.arn
  runtime                        = "python3.12"
  handler                        = "tool.handler"
  architectures                  = ["arm64"]
  filename                       = data.archive_file.tool.output_path
  source_code_hash               = data.archive_file.tool.output_base64sha256
  timeout                        = 5
  reserved_concurrent_executions = 5
  tags                           = local.tags
}

module "gateway" {
  source = "../../modules/agentcore-gateway"

  name                 = var.name
  permissions_boundary = var.permissions_boundary
  tags                 = local.tags

  lambda_targets = {
    "text-tool" = {
      lambda_arn  = aws_lambda_function.tool.arn
      description = "Stateless text utilities"
      tools = {
        word_count = {
          description = "Count whitespace-separated words in a string."
          properties = {
            text = { type = "string", description = "Text to count", required = true }
          }
        }
      }
    }
  }
}

data "aws_iam_policy_document" "client" {
  statement {
    sid       = "InvokeGateway"
    actions   = ["bedrock-agentcore:InvokeGateway"]
    resources = [module.gateway.arn]
  }

  dynamic "statement" {
    for_each = var.image_reference == null ? [] : [1]
    content {
      sid       = "InvokeNamedRuntimeEndpoint"
      actions   = ["bedrock-agentcore:InvokeAgentRuntime"]
      resources = [module.runtime.runtime_arn, module.runtime.endpoint_arn]
    }
  }
}
