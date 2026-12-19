data "aws_partition" "current" {}
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  account        = data.aws_caller_identity.current.account_id
  gateway_prefix = "arn:${data.aws_partition.current.partition}:bedrock-agentcore:${data.aws_region.current.region}:${local.account}:gateway/${var.name}-"
}

data "aws_iam_policy_document" "execution" {
  count = length(var.lambda_targets) == 0 ? 0 : 1

  statement {
    actions   = ["lambda:InvokeFunction"]
    resources = [for target in values(var.lambda_targets) : target.lambda_arn]
  }
}

module "execution_role" {
  source = "../iam-role"

  name                 = "${var.name}-gateway"
  service_principal    = "bedrock-agentcore.amazonaws.com"
  permissions_boundary = var.permissions_boundary
  create_policy        = length(var.lambda_targets) > 0
  policy_json          = one(data.aws_iam_policy_document.execution[*].json)
  tags                 = var.tags

  trust_conditions = [
    { test = "StringEquals", variable = "aws:SourceAccount", values = [local.account] },
    { test = "ArnLike", variable = "aws:SourceArn", values = ["${local.gateway_prefix}*"] },
  ]
}

resource "aws_bedrockagentcore_gateway" "this" {
  name            = var.name
  protocol_type   = "MCP"
  role_arn        = module.execution_role.arn
  authorizer_type = var.jwt_authorizer == null ? "AWS_IAM" : "CUSTOM_JWT"
  kms_key_arn     = var.kms_key_arn
  tags            = var.tags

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
}

resource "aws_bedrockagentcore_gateway_target" "lambda" {
  for_each = var.lambda_targets

  name               = each.key
  gateway_identifier = aws_bedrockagentcore_gateway.this.gateway_id
  description        = each.value.description

  credential_provider_configuration {
    gateway_iam_role {}
  }

  target_configuration {
    mcp {
      lambda {
        lambda_arn = each.value.lambda_arn

        tool_schema {
          dynamic "inline_payload" {
            for_each = each.value.tools
            content {
              name        = inline_payload.key
              description = inline_payload.value.description

              input_schema {
                type = "object"

                dynamic "property" {
                  for_each = inline_payload.value.properties
                  content {
                    name        = property.key
                    type        = property.value.type
                    description = property.value.description
                    required    = property.value.required
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
