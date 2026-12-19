output "repository_url" {
  description = "ECR repository to which the ARM64 chatbot image should be pushed."
  value       = module.runtime.repository_url
}

output "nvidia_secret_arn" {
  description = "ARN of the secret whose value holds the NVIDIA API key."
  value       = aws_secretsmanager_secret.nvidia.arn
}

output "runtime_arn" {
  description = "ARN for the InvokeAgentRuntime request."
  value       = module.runtime.runtime_arn
}

output "endpoint_name" {
  description = "Qualifier for the InvokeAgentRuntime request."
  value       = module.runtime.endpoint_name
}

output "gateway_url" {
  description = "MCP endpoint URL; clients must sign requests with SigV4."
  value       = module.gateway.url
}

output "client_policy_json" {
  description = "Example identity policy for a trusted backend that calls the runtime and/or gateway."
  value       = data.aws_iam_policy_document.client.json
}
