# DynamoDB table

Creates a pay-per-request table with server-side encryption, PITR and deletion protection. Give `key_types` a scalar type for every table and GSI key. Set `ttl_attribute` to enable asynchronous expiry; applications that need a hard retention cutoff should also ignore expired items at read time. Without `kms_key_arn` the module uses the AWS-managed DynamoDB KMS key.

To intentionally destroy a protected table, first apply with `deletion_protection_enabled = false`. Confirm backups and retention obligations before doing so.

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
| [aws_dynamodb_table.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_table) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_deletion_protection_enabled"></a> [deletion\_protection\_enabled](#input\_deletion\_protection\_enabled) | Prevent accidental table deletion. | `bool` | `true` | no |
| <a name="input_global_secondary_indexes"></a> [global\_secondary\_indexes](#input\_global\_secondary\_indexes) | Global secondary indexes keyed by name. | <pre>map(object({<br/>    partition_key      = string<br/>    sort_key           = optional(string)<br/>    projection_type    = optional(string, "KEYS_ONLY")<br/>    non_key_attributes = optional(list(string), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_key_types"></a> [key\_types](#input\_key\_types) | Map of table and index key names to DynamoDB scalar types (S, N, or B). | `map(string)` | n/a | yes |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Optional customer-managed KMS key ARN; otherwise use the AWS-managed DynamoDB key. | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | DynamoDB table name. | `string` | n/a | yes |
| <a name="input_partition_key"></a> [partition\_key](#input\_partition\_key) | Partition key attribute name. | `string` | n/a | yes |
| <a name="input_pitr_enabled"></a> [pitr\_enabled](#input\_pitr\_enabled) | Enable DynamoDB point-in-time recovery. | `bool` | `true` | no |
| <a name="input_sort_key"></a> [sort\_key](#input\_sort\_key) | Optional sort key attribute name. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags assigned to the table. | `map(string)` | `{}` | no |
| <a name="input_ttl_attribute"></a> [ttl\_attribute](#input\_ttl\_attribute) | Optional attribute name holding a Unix expiry timestamp in seconds. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_arn"></a> [arn](#output\_arn) | Table ARN. |
| <a name="output_name"></a> [name](#output\_name) | Table name. |
<!-- END_TF_DOCS -->