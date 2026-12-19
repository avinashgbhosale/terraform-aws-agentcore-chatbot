data "aws_partition" "current" {}
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  partition      = data.aws_partition.current.partition
  region         = data.aws_region.current.region
  account        = data.aws_caller_identity.current.account_id
  agentcore_arn  = "arn:${local.partition}:bedrock-agentcore:${local.region}:${local.account}"
  logs_arn       = "arn:${local.partition}:logs:${local.region}:${local.account}"
  log_group      = "${local.logs_arn}:log-group:/aws/bedrock-agentcore/runtimes/${var.name}-*"
  identity_dir   = "${local.agentcore_arn}:workload-identity-directory/default"
  repository_arn = "arn:${local.partition}:ecr:${local.region}:${local.account}:repository/${var.repository_name}"
  repository_url = "${local.account}.dkr.ecr.${local.region}.${data.aws_partition.current.dns_suffix}/${var.repository_name}"
  enabled        = var.image_reference != null
}

resource "aws_ecr_repository" "this" {
  count = var.create_repository ? 1 : 0

  name                 = var.repository_name
  image_tag_mutability = "IMMUTABLE"
  tags                 = var.tags

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = var.repository_kms_key_arn
  }
}

data "aws_iam_policy_document" "execution" {
  count = local.enabled ? 1 : 0

  statement {
    sid       = "EcrPull"
    actions   = ["ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
    resources = [local.repository_arn]
  }

  statement {
    sid       = "EcrAuthorization"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid       = "RuntimeLogGroups"
    actions   = ["logs:CreateLogGroup", "logs:PutResourcePolicy"]
    resources = [local.log_group]
  }

  statement {
    sid       = "DescribeLogGroups"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
  }

  statement {
    sid       = "RuntimeLogStreams"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group}:log-stream:*"]
  }

  statement {
    sid       = "RuntimeMetrics"
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["bedrock-agentcore"]
    }
  }

  statement {
    sid       = "WorkloadAccessToken"
    actions   = ["bedrock-agentcore:GetWorkloadAccessToken"]
    resources = [local.identity_dir, "${local.identity_dir}/workload-identity/${var.name}-*"]
  }

  dynamic "statement" {
    for_each = var.enable_xray ? [1] : []
    content {
      sid       = "XRayTelemetry"
      actions   = ["xray:PutTraceSegments", "xray:PutTelemetryRecords", "xray:GetSamplingRules", "xray:GetSamplingTargets"]
      resources = ["*"]
    }
  }

  dynamic "statement" {
    for_each = var.dynamodb_access
    content {
      actions   = statement.value.actions
      resources = statement.value.resource_arns
    }
  }

  dynamic "statement" {
    for_each = length(var.secret_arns) > 0 ? [1] : []
    content {
      sid       = "ReadApplicationSecrets"
      actions   = ["secretsmanager:GetSecretValue"]
      resources = var.secret_arns
    }
  }

  dynamic "statement" {
    for_each = length(var.secret_kms_key_arns) > 0 ? [1] : []
    content {
      sid       = "DecryptApplicationSecrets"
      actions   = ["kms:Decrypt"]
      resources = var.secret_kms_key_arns

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = ["secretsmanager.${local.region}.${data.aws_partition.current.dns_suffix}"]
      }

      condition {
        test     = "StringEquals"
        variable = "kms:EncryptionContext:SecretARN"
        values   = var.secret_arns
      }
    }
  }

  dynamic "statement" {
    for_each = length(var.bedrock_model_arns) > 0 ? [1] : []
    content {
      sid       = "InvokeBedrockModels"
      actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
      resources = var.bedrock_model_arns
    }
  }
}

module "execution_role" {
  count  = local.enabled ? 1 : 0
  source = "../iam-role"

  name                 = "${var.name}-runtime"
  service_principal    = "bedrock-agentcore.amazonaws.com"
  permissions_boundary = var.permissions_boundary
  policy_json          = data.aws_iam_policy_document.execution[0].json
  tags                 = var.tags

  trust_conditions = [
    { test = "StringEquals", variable = "aws:SourceAccount", values = [local.account] },
    { test = "ArnLike", variable = "aws:SourceArn", values = ["${local.agentcore_arn}:runtime/${var.name}-*"] },
  ]
}

resource "aws_bedrockagentcore_agent_runtime" "this" {
  count = local.enabled ? 1 : 0

  agent_runtime_name    = var.name
  role_arn              = module.execution_role[0].arn
  environment_variables = var.environment_variables
  tags                  = var.tags

  agent_runtime_artifact {
    container_configuration {
      container_uri = "${local.repository_url}${var.image_reference}"
    }
  }

  network_configuration {
    network_mode = var.vpc == null ? "PUBLIC" : "VPC"

    dynamic "network_mode_config" {
      for_each = var.vpc == null ? [] : [var.vpc]
      content {
        subnets         = network_mode_config.value.subnet_ids
        security_groups = network_mode_config.value.security_group_ids
      }
    }
  }

  protocol_configuration {
    server_protocol = "HTTP"
  }

  dynamic "authorizer_configuration" {
    for_each = var.jwt_authorizer == null ? [] : [var.jwt_authorizer]
    content {
      custom_jwt_authorizer {
        discovery_url    = authorizer_configuration.value.discovery_url
        allowed_audience = authorizer_configuration.value.allowed_audience
        allowed_clients  = authorizer_configuration.value.allowed_clients
        allowed_scopes   = authorizer_configuration.value.allowed_scopes
      }
    }
  }

  depends_on = [aws_ecr_repository.this]
}

resource "aws_bedrockagentcore_agent_runtime_endpoint" "this" {
  count = local.enabled ? 1 : 0

  name                  = var.endpoint_name
  agent_runtime_id      = aws_bedrockagentcore_agent_runtime.this[0].agent_runtime_id
  agent_runtime_version = aws_bedrockagentcore_agent_runtime.this[0].agent_runtime_version
  tags                  = var.tags
}
