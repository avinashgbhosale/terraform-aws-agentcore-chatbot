variable "aws_region" {
  description = "An AWS region supporting AgentCore Runtime and Gateway."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for resources in this chatbot environment."
  type        = string
  default     = "nemotron-chatbot"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,31}$", var.name))
    error_message = "Use 3–32 lowercase letters, digits, or hyphens, starting with a letter."
  }
}

variable "image_reference" {
  description = "Image tag or digest suffix in the ECR repository; leave null for the first apply."
  type        = string
  default     = null
}

variable "nvidia_model" {
  description = "NVIDIA API Catalog chat model ID."
  type        = string
  default     = "nvidia/nemotron-3-ultra-550b-a55b"
}

variable "session_ttl_days" {
  description = "Number of days to keep chat history after the last turn."
  type        = number
  default     = 7

  validation {
    condition     = var.session_ttl_days >= 1 && var.session_ttl_days <= 365 && floor(var.session_ttl_days) == var.session_ttl_days
    error_message = "Supply an integer from 1 to 365."
  }
}

variable "deletion_protection_enabled" {
  description = "Enable deletion protection on both DynamoDB tables."
  type        = bool
  default     = true
}

variable "permissions_boundary" {
  description = "Optional IAM boundary for the Runtime, Gateway, and Lambda execution roles."
  type        = string
  default     = null
}

variable "tags" {
  description = "Additional resource tags."
  type        = map(string)
  default     = {}
}
