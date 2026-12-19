output "arn" {
  description = "Gateway ARN for identity-based invocation policies."
  value       = aws_bedrockagentcore_gateway.this.gateway_arn
}

output "url" {
  description = "MCP endpoint URL."
  value       = aws_bedrockagentcore_gateway.this.gateway_url
}

output "target_ids" {
  description = "Map of target names to AgentCore IDs."
  value       = { for name, target in aws_bedrockagentcore_gateway_target.lambda : name => target.target_id }
}

output "execution_role_arn" {
  description = "Gateway execution role ARN."
  value       = module.execution_role.arn
}
