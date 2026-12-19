# IAM role

Creates one execution role for an AWS service principal and, by default, one inline permissions policy. Supply a policy document limited to the actions and resource ARNs the service needs. Add trust conditions when the service supports them; the AgentCore modules set both account and source ARN conditions. Set `permissions_boundary` to apply an account-approved managed boundary, not to grant permissions.

Use `create_policy = false` only for a role that needs no AWS resource access.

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

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_policy_document.trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_create_policy"></a> [create\_policy](#input\_create\_policy) | Whether to attach the inline policy. Set false only for roles that need no permissions. | `bool` | `true` | no |
| <a name="input_name"></a> [name](#input\_name) | IAM role and inline policy name. | `string` | n/a | yes |
| <a name="input_permissions_boundary"></a> [permissions\_boundary](#input\_permissions\_boundary) | Optional IAM managed policy ARN used as a permissions boundary. | `string` | `null` | no |
| <a name="input_policy_json"></a> [policy\_json](#input\_policy\_json) | Optional inline permissions policy JSON. | `string` | `null` | no |
| <a name="input_service_principal"></a> [service\_principal](#input\_service\_principal) | AWS service principal permitted to assume the role. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags assigned to the IAM role. | `map(string)` | `{}` | no |
| <a name="input_trust_conditions"></a> [trust\_conditions](#input\_trust\_conditions) | Conditions for the service's sts:AssumeRole statement. | <pre>list(object({<br/>    test     = string<br/>    variable = string<br/>    values   = list(string)<br/>  }))</pre> | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_arn"></a> [arn](#output\_arn) | Execution role ARN. |
| <a name="output_name"></a> [name](#output\_name) | Execution role name. |
<!-- END_TF_DOCS -->