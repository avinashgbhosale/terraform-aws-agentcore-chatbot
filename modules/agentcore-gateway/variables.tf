variable "name" {
  description = "AgentCore gateway name."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9-]{0,47}$", var.name))
    error_message = "Use 1–48 letters, digits or hyphens, starting with a letter."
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

variable "lambda_targets" {
  description = "Named Lambda targets with inline MCP tools and scalar input fields."
  type = map(object({
    lambda_arn  = string
    description = optional(string)
    tools = map(object({
      description = string
      properties = optional(map(object({
        type        = string
        description = optional(string)
        required    = optional(bool, false)
      })), {})
    }))
  }))
  default = {}

  validation {
    condition = alltrue([for name, target in var.lambda_targets :
      can(regex("^[A-Za-z][A-Za-z0-9-]{0,47}$", name)) &&
      can(regex("^arn:[^:]+:lambda:[^:]+:[0-9]{12}:function:[A-Za-z0-9_-]+(:[A-Za-z0-9_$-]+)?$", target.lambda_arn)) &&
      length(target.tools) > 0 &&
      alltrue([for tool_name, tool in target.tools :
        can(regex("^[A-Za-z0-9_-]{1,64}$", tool_name)) && length(trimspace(tool.description)) > 0 &&
        alltrue([for field in values(tool.properties) : contains(["string", "number", "integer", "boolean"], field.type)])
      ])
    ])
    error_message = "Use valid target and tool names, exact Lambda ARNs, and scalar tool properties."
  }
}

variable "kms_key_arn" {
  description = "Optional customer-managed KMS key ARN for gateway data."
  type        = string
  default     = null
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
