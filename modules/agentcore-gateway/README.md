# AgentCore gateway

Creates an MCP gateway protected by AWS IAM (SigV4) or explicitly configured custom JWT auth (Cognito or another OIDC provider). Each target maps to an exact Lambda function ARN (optionally qualified) and contains a set of named tools with scalar input properties. The gateway role can invoke only these functions; the Lambda functions have separate execution roles. For cross-account Lambda targets, the function owner must additionally authorize the gateway execution role in the function's resource policy.

The gateway trust policy is scoped to the account, region, and gateway name. The module never creates an unauthenticated gateway.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.75.0, < 7.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.75.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_execution_role"></a> [execution\_role](#module\_execution\_role) | ../iam-role | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_bedrockagentcore_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagentcore_gateway) | resource |
| [aws_bedrockagentcore_gateway_target.lambda](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagentcore_gateway_target) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_jwt_authorizer"></a> [jwt\_authorizer](#input\_jwt\_authorizer) | Optional custom OIDC/Cognito JWT authorizer. Null uses AWS IAM. | <pre>object({<br/>    discovery_url    = string<br/>    allowed_audience = optional(set(string))<br/>    allowed_clients  = optional(set(string))<br/>    allowed_scopes   = optional(set(string))<br/>  })</pre> | `null` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Optional customer-managed KMS key ARN for gateway data. | `string` | `null` | no |
| <a name="input_lambda_targets"></a> [lambda\_targets](#input\_lambda\_targets) | Named Lambda targets with inline MCP tools and scalar input fields. | <pre>map(object({<br/>    lambda_arn  = string<br/>    description = optional(string)<br/>    tools = map(object({<br/>      description = string<br/>      properties = optional(map(object({<br/>        type        = string<br/>        description = optional(string)<br/>        required    = optional(bool, false)<br/>      })), {})<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_name"></a> [name](#input\_name) | AgentCore gateway name. | `string` | n/a | yes |
| <a name="input_permissions_boundary"></a> [permissions\_boundary](#input\_permissions\_boundary) | Optional permissions boundary policy ARN for the execution role. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags assigned to supported resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_arn"></a> [arn](#output\_arn) | Gateway ARN for identity-based invocation policies. |
| <a name="output_execution_role_arn"></a> [execution\_role\_arn](#output\_execution\_role\_arn) | Gateway execution role ARN. |
| <a name="output_target_ids"></a> [target\_ids](#output\_target\_ids) | Map of target names to AgentCore IDs. |
| <a name="output_url"></a> [url](#output\_url) | MCP endpoint URL. |
<!-- END_TF_DOCS -->