variable "name" {
  description = "IAM role and inline policy name."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9+=,.@_-]{1,64}$", var.name))
    error_message = "Use an IAM role name of 1–64 characters."
  }
}

variable "service_principal" {
  description = "AWS service principal permitted to assume the role."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9.-]+\\.amazonaws\\.com(\\.cn)?$", var.service_principal))
    error_message = "Supply an AWS service principal, not an account or wildcard."
  }
}

variable "trust_conditions" {
  description = "Conditions for the service's sts:AssumeRole statement."
  type = list(object({
    test     = string
    variable = string
    values   = list(string)
  }))
  default = []

  validation {
    condition     = alltrue([for condition in var.trust_conditions : length(condition.values) > 0])
    error_message = "Every trust condition needs at least one value."
  }
}

variable "permissions_boundary" {
  description = "Optional IAM managed policy ARN used as a permissions boundary."
  type        = string
  default     = null

  validation {
    condition     = var.permissions_boundary == null ? true : can(regex("^arn:[^:]+:iam::[0-9]{12}:policy/.+$", var.permissions_boundary))
    error_message = "Supply an IAM managed policy ARN."
  }
}

variable "policy_json" {
  description = "Optional inline permissions policy JSON."
  type        = string
  default     = null

  validation {
    condition     = var.create_policy ? can(jsondecode(var.policy_json).Statement) : var.policy_json == null
    error_message = "Supply an IAM policy JSON document containing Statement."
  }
}

variable "create_policy" {
  description = "Whether to attach the inline policy. Set false only for roles that need no permissions."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags assigned to the IAM role."
  type        = map(string)
  default     = {}
}
