output "repository_url" {
  description = "Private ECR repository URL, available during bootstrap."
  value       = var.create_repository ? aws_ecr_repository.this[0].repository_url : local.repository_url
}

output "runtime_arn" {
  description = "Runtime ARN, or null before an image is set."
  value       = one(aws_bedrockagentcore_agent_runtime.this[*].agent_runtime_arn)
}

output "endpoint_arn" {
  description = "Named Runtime endpoint ARN, or null before an image is set."
  value       = one(aws_bedrockagentcore_agent_runtime_endpoint.this[*].agent_runtime_endpoint_arn)
}

output "endpoint_name" {
  description = "Endpoint qualifier for InvokeAgentRuntime, or null before an image is set."
  value       = one(aws_bedrockagentcore_agent_runtime_endpoint.this[*].name)
}

output "execution_role_arn" {
  description = "Runtime execution role ARN, or null before an image is set."
  value       = one(module.execution_role[*].arn)
}
