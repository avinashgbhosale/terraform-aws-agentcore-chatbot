output "arn" {
  description = "Execution role ARN."
  value       = aws_iam_role.this.arn
  depends_on  = [aws_iam_role_policy.this]
}

output "name" {
  description = "Execution role name."
  value       = aws_iam_role.this.name
}
