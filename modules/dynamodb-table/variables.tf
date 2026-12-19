variable "name" {
  description = "DynamoDB table name."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]{3,255}$", var.name))
    error_message = "Use a DynamoDB table name of 3–255 letters, digits, underscores, periods, or hyphens."
  }
}

variable "partition_key" {
  description = "Partition key attribute name."
  type        = string

  validation {
    condition     = length(trimspace(var.partition_key)) > 0
    error_message = "The partition key name must not be empty."
  }
}

variable "sort_key" {
  description = "Optional sort key attribute name."
  type        = string
  default     = null
}

variable "key_types" {
  description = "Map of table and index key names to DynamoDB scalar types (S, N, or B)."
  type        = map(string)

  validation {
    condition     = alltrue([for type in values(var.key_types) : contains(["S", "N", "B"], type)])
    error_message = "Key attribute types must be S, N, or B."
  }
}

variable "global_secondary_indexes" {
  description = "Global secondary indexes keyed by name."
  type = map(object({
    partition_key      = string
    sort_key           = optional(string)
    projection_type    = optional(string, "KEYS_ONLY")
    non_key_attributes = optional(list(string), [])
  }))
  default = {}

  validation {
    condition = alltrue([for index in values(var.global_secondary_indexes) :
      contains(["ALL", "KEYS_ONLY", "INCLUDE"], index.projection_type) &&
      ((index.projection_type == "INCLUDE") == (length(index.non_key_attributes) > 0))
    ])
    error_message = "Choose ALL, KEYS_ONLY, or INCLUDE; only INCLUDE requires non-key attributes."
  }
}

variable "ttl_attribute" {
  description = "Optional attribute name holding a Unix expiry timestamp in seconds."
  type        = string
  default     = null
}

variable "pitr_enabled" {
  description = "Enable DynamoDB point-in-time recovery."
  type        = bool
  default     = true
}

variable "deletion_protection_enabled" {
  description = "Prevent accidental table deletion."
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "Optional customer-managed KMS key ARN; otherwise use the AWS-managed DynamoDB key."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags assigned to the table."
  type        = map(string)
  default     = {}
}
