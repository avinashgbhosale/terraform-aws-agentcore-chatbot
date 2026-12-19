# AgentCore runtime

Deploys a Linux ARM64 HTTP container from private ECR in the same account and region, with a named endpoint that follows the deployed runtime version. To bootstrap an ECR repository, apply with `create_repository = true` and `image_reference = null`, push an image, then supply the image digest (recommended) or an immutable tag. The module does not build or push images.

The default inbound authorizer is AWS IAM (SigV4); use `jwt_authorizer` for Cognito or a different OIDC provider. `PUBLIC` is a network mode, not anonymous access. In VPC mode, supply private subnets and security groups with working DNS and routes to your dependencies. For the example those are Secrets Manager, DynamoDB, and the external NVIDIA API. AgentCore manages VPC interfaces through its service-linked role; a first deployment may require the deployment identity to create it.

The runtime role trusts only AgentCore requests from the same account and region matching the runtime name. The permissions policy grants registry authentication, pulls from one repository, service logging, AgentCore metrics, and reading the matching workload token. Optional DynamoDB, Secrets Manager, KMS, Bedrock, and X-Ray permissions are enabled separately. Do not put credentials into `environment_variables`.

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
| [aws_bedrockagentcore_agent_runtime.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagentcore_agent_runtime) | resource |
| [aws_bedrockagentcore_agent_runtime_endpoint.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagentcore_agent_runtime_endpoint) | resource |
| [aws_ecr_repository.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_bedrock_model_arns"></a> [bedrock\_model\_arns](#input\_bedrock\_model\_arns) | Optional exact Bedrock model or inference profile ARNs, including any required backing model ARNs. | `set(string)` | `[]` | no |
| <a name="input_create_repository"></a> [create\_repository](#input\_create\_repository) | Whether this module manages the repository. | `bool` | `false` | no |
| <a name="input_dynamodb_access"></a> [dynamodb\_access](#input\_dynamodb\_access) | Named statements pairing specific data-plane actions with exact table/index ARNs. | <pre>map(object({<br/>    actions       = set(string)<br/>    resource_arns = set(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_enable_xray"></a> [enable\_xray](#input\_enable\_xray) | Grant X-Ray telemetry and sampling access when using tracing. | `bool` | `false` | no |
| <a name="input_endpoint_name"></a> [endpoint\_name](#input\_endpoint\_name) | Named endpoint advanced to each Terraform-deployed runtime version. | `string` | `"live"` | no |
| <a name="input_environment_variables"></a> [environment\_variables](#input\_environment\_variables) | Non-secret runtime environment variables. Supply secret ARNs, not secret values. | `map(string)` | `{}` | no |
| <a name="input_image_reference"></a> [image\_reference](#input\_image\_reference) | Image suffix (:tag or @sha256:digest). Null leaves the runtime, role and endpoint disabled for repository bootstrap. | `string` | `null` | no |
| <a name="input_jwt_authorizer"></a> [jwt\_authorizer](#input\_jwt\_authorizer) | Optional custom OIDC/Cognito JWT authorizer. Null uses AWS IAM. | <pre>object({<br/>    discovery_url    = string<br/>    allowed_audience = optional(set(string))<br/>    allowed_clients  = optional(set(string))<br/>    allowed_scopes   = optional(set(string))<br/>  })</pre> | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | AgentCore runtime name. | `string` | n/a | yes |
| <a name="input_permissions_boundary"></a> [permissions\_boundary](#input\_permissions\_boundary) | Optional permissions boundary policy ARN for the execution role. | `string` | `null` | no |
| <a name="input_repository_kms_key_arn"></a> [repository\_kms\_key\_arn](#input\_repository\_kms\_key\_arn) | Optional customer-managed key for a managed ECR repository. | `string` | `null` | no |
| <a name="input_repository_name"></a> [repository\_name](#input\_repository\_name) | Same-account, same-region private ECR repository for the runtime image. | `string` | n/a | yes |
| <a name="input_secret_arns"></a> [secret\_arns](#input\_secret\_arns) | Exact Secrets Manager secret ARNs readable by the runtime. | `set(string)` | `[]` | no |
| <a name="input_secret_kms_key_arns"></a> [secret\_kms\_key\_arns](#input\_secret\_kms\_key\_arns) | Optional exact CMK ARNs used by the permitted secrets. | `set(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags assigned to supported resources. | `map(string)` | `{}` | no |
| <a name="input_vpc"></a> [vpc](#input\_vpc) | Optional private subnets and security groups. Null uses PUBLIC networking. | <pre>object({<br/>    subnet_ids         = set(string)<br/>    security_group_ids = set(string)<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_endpoint_arn"></a> [endpoint\_arn](#output\_endpoint\_arn) | Named Runtime endpoint ARN, or null before an image is set. |
| <a name="output_endpoint_name"></a> [endpoint\_name](#output\_endpoint\_name) | Endpoint qualifier for InvokeAgentRuntime, or null before an image is set. |
| <a name="output_execution_role_arn"></a> [execution\_role\_arn](#output\_execution\_role\_arn) | Runtime execution role ARN, or null before an image is set. |
| <a name="output_repository_url"></a> [repository\_url](#output\_repository\_url) | Private ECR repository URL, available during bootstrap. |
| <a name="output_runtime_arn"></a> [runtime\_arn](#output\_runtime\_arn) | Runtime ARN, or null before an image is set. |
<!-- END_TF_DOCS -->