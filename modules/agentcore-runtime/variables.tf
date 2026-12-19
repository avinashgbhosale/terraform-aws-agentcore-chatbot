variable "name" {
  description = "AgentCore runtime name."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,47}$", var.name))
    error_message = "Use 1–48 letters, digits, or underscores, starting with a letter."
  }
}

variable "endpoint_name" {
  description = "Named endpoint advanced to each Terraform-deployed runtime version."
  type        = string
  default     = "live"

  validation {
    condition     = var.endpoint_name != "DEFAULT" && can(regex("^[A-Za-z][A-Za-z0-9_]{0,47}$", var.endpoint_name))
    error_message = "Use 1–48 letters, digits or underscores, starting with a letter; DEFAULT is reserved."
  }
}

variable "repository_name" {
  description = "Same-account, same-region private ECR repository for the runtime image."
  type        = string

  validation {
    condition     = length(var.repository_name) >= 2 && length(var.repository_name) <= 256 && can(regex("^[a-z0-9]+([._/-][a-z0-9]+)*$", var.repository_name))
    error_message = "Supply a lowercase ECR repository name without its registry, tag, or digest."
  }
}

variable "create_repository" {
  description = "Whether this module manages the repository."
  type        = bool
  default     = false
}

variable "repository_kms_key_arn" {
  description = "Optional customer-managed key for a managed ECR repository."
  type        = string
  default     = null
}

variable "image_reference" {
  description = "Image suffix (:tag or @sha256:digest). Null leaves the runtime, role and endpoint disabled for repository bootstrap."
  type        = string
  default     = null

  validation {
    condition     = var.image_reference == null ? true : can(regex("^(:[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}|@sha256:[a-f0-9]{64})$", var.image_reference))
    error_message = "Supply an image tag with ':' or a digest with '@sha256:'."
  }
}

variable "environment_variables" {
  description = "Non-secret runtime environment variables. Supply secret ARNs, not secret values."
  type        = map(string)
  default     = {}
}

variable "vpc" {
  description = "Optional private subnets and security groups. Null uses PUBLIC networking."
  type = object({
    subnet_ids         = set(string)
    security_group_ids = set(string)
  })
  default = null

  validation {
    condition = var.vpc == null ? true : (
      length(var.vpc.subnet_ids) > 0 && length(var.vpc.security_group_ids) > 0 &&
      alltrue([for id in var.vpc.subnet_ids : can(regex("^subnet-[0-9a-f]+$", id))]) &&
      alltrue([for id in var.vpc.security_group_ids : can(regex("^sg-[0-9a-f]+$", id))])
    )
    error_message = "VPC mode needs subnet IDs and security group IDs."
  }
}

variable "jwt_authorizer" {
  description = "Optional custom OIDC/Cognito JWT authorizer. Null uses AWS IAM."
  type = object({
    discovery_url    = string
    allowed_audience = optional(set(string))
    allowed_clients  = optional(set(string))
    allowed_scopes   = optional(set(string))
  })
  default = null

  validation {
    condition = var.jwt_authorizer == null ? true : (
      startswith(var.jwt_authorizer.discovery_url, "https://") &&
      (try(length(var.jwt_authorizer.allowed_audience), 0) + try(length(var.jwt_authorizer.allowed_clients), 0) > 0)
    )
    error_message = "Use an HTTPS OIDC discovery URL and supply at least one allowed audience or client."
  }
}

variable "dynamodb_access" {
  description = "Named statements pairing specific data-plane actions with exact table/index ARNs."
  type = map(object({
    actions       = set(string)
    resource_arns = set(string)
  }))
  default = {}

  validation {
    condition = alltrue([for statement in values(var.dynamodb_access) :
      length(statement.actions) > 0 && length(statement.resource_arns) > 0 &&
      alltrue([for action in statement.actions : contains([
        "dynamodb:BatchGetItem", "dynamodb:BatchWriteItem", "dynamodb:ConditionCheckItem", "dynamodb:DeleteItem",
        "dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:Query", "dynamodb:UpdateItem",
      ], action)]) &&
      alltrue([for arn in statement.resource_arns : can(regex("^arn:[^:]+:dynamodb:[^:]+:[0-9]{12}:table/[A-Za-z0-9_.-]+(/index/[A-Za-z0-9_.-]+)?$", arn)) && length(regexall("[*?]", arn)) == 0])
    ])
    error_message = "Use supported DynamoDB data-plane actions and exact table/index ARNs."
  }
}

variable "secret_arns" {
  description = "Exact Secrets Manager secret ARNs readable by the runtime."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.secret_arns : can(regex("^arn:[^:]+:secretsmanager:[^:]+:[0-9]{12}:secret:[A-Za-z0-9/_+=.@-]+$", arn)) && length(regexall("[*?]", arn)) == 0])
    error_message = "Supply exact Secrets Manager secret ARNs."
  }
}

variable "secret_kms_key_arns" {
  description = "Optional exact CMK ARNs used by the permitted secrets."
  type        = set(string)
  default     = []

  validation {
    condition = (length(var.secret_kms_key_arns) == 0 || length(var.secret_arns) > 0) && alltrue([
      for arn in var.secret_kms_key_arns : can(regex("^arn:[^:]+:kms:[^:]+:[0-9]{12}:key/[A-Za-z0-9-]+$", arn)) && length(regexall("[*?]", arn)) == 0
    ])
    error_message = "Specify exact KMS key ARNs only when secret ARNs are configured."
  }
}

variable "bedrock_model_arns" {
  description = "Optional exact Bedrock model or inference profile ARNs, including any required backing model ARNs."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.bedrock_model_arns : can(regex("^arn:[^:]+:bedrock:[^:]+:([0-9]{12})?:[^/]+/.+$", arn)) && length(regexall("[*?]", arn)) == 0])
    error_message = "Supply exact Bedrock model or inference profile ARNs."
  }
}

variable "enable_xray" {
  description = "Grant X-Ray telemetry and sampling access when using tracing."
  type        = bool
  default     = false
}

variable "permissions_boundary" {
  description = "Optional permissions boundary policy ARN for the execution role."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags assigned to supported resources."
  type        = map(string)
  default     = {}
}
