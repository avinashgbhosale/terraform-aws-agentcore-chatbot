# NVIDIA Nemotron chatbot example

Follow [the deployment guide](../../README.md#deploy-the-example). This example provisions one private ECR repository, two DynamoDB tables, a KMS-encrypted secret container, a named AgentCore Runtime endpoint, and a separate AgentCore MCP gateway with a sample Lambda target. `image_reference = null` bootstraps the stack without creating a runtime endpoint.

The Gateway demonstrates signed access to a stateless text tool. The example chatbot does not automatically dispatch model tool calls. Use the `client_policy_json` output as a starting point for a trusted backend role and keep only the statements it needs.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_archive"></a> [archive](#requirement\_archive) | ~> 2.7 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.75.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_archive"></a> [archive](#provider\_archive) | 2.8.1 |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.75.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_gateway"></a> [gateway](#module\_gateway) | ../../modules/agentcore-gateway | n/a |
| <a name="module_history"></a> [history](#module\_history) | ../../modules/dynamodb-table | n/a |
| <a name="module_runtime"></a> [runtime](#module\_runtime) | ../../modules/agentcore-runtime | n/a |
| <a name="module_sessions"></a> [sessions](#module\_sessions) | ../../modules/dynamodb-table | n/a |
| <a name="module_tool_role"></a> [tool\_role](#module\_tool\_role) | ../../modules/iam-role | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_log_group.tool](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_kms_key.example](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_lambda_function.tool](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function) | resource |
| [aws_secretsmanager_secret.nvidia](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [archive_file.tool](https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file) | data source |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.client](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.example_key](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.tool](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | An AWS region supporting AgentCore Runtime and Gateway. | `string` | `"us-east-1"` | no |
| <a name="input_deletion_protection_enabled"></a> [deletion\_protection\_enabled](#input\_deletion\_protection\_enabled) | Enable deletion protection on both DynamoDB tables. | `bool` | `true` | no |
| <a name="input_image_reference"></a> [image\_reference](#input\_image\_reference) | Image tag or digest suffix in the ECR repository; leave null for the first apply. | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Prefix for resources in this chatbot environment. | `string` | `"nemotron-chatbot"` | no |
| <a name="input_nvidia_model"></a> [nvidia\_model](#input\_nvidia\_model) | NVIDIA API Catalog chat model ID. | `string` | `"nvidia/nemotron-3-ultra-550b-a55b"` | no |
| <a name="input_permissions_boundary"></a> [permissions\_boundary](#input\_permissions\_boundary) | Optional IAM boundary for the Runtime, Gateway, and Lambda execution roles. | `string` | `null` | no |
| <a name="input_session_ttl_days"></a> [session\_ttl\_days](#input\_session\_ttl\_days) | Number of days to keep chat history after the last turn. | `number` | `7` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Additional resource tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_client_policy_json"></a> [client\_policy\_json](#output\_client\_policy\_json) | Example identity policy for a trusted backend that calls the runtime and/or gateway. |
| <a name="output_endpoint_name"></a> [endpoint\_name](#output\_endpoint\_name) | Qualifier for the InvokeAgentRuntime request. |
| <a name="output_gateway_url"></a> [gateway\_url](#output\_gateway\_url) | MCP endpoint URL; clients must sign requests with SigV4. |
| <a name="output_nvidia_secret_arn"></a> [nvidia\_secret\_arn](#output\_nvidia\_secret\_arn) | ARN of the secret whose value holds the NVIDIA API key. |
| <a name="output_repository_url"></a> [repository\_url](#output\_repository\_url) | ECR repository to which the ARM64 chatbot image should be pushed. |
| <a name="output_runtime_arn"></a> [runtime\_arn](#output\_runtime\_arn) | ARN for the InvokeAgentRuntime request. |
<!-- END_TF_DOCS -->