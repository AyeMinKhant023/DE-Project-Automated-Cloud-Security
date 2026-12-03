output "lambda_function_name" {
  description = "Name of the WAF auto-remediation Lambda function"
  value       = aws_lambda_function.waf_remediate.function_name
}

output "lambda_function_arn" {
  description = "ARN of the WAF auto-remediation Lambda function"
  value       = aws_lambda_function.waf_remediate.arn
}

output "log_group_name" {
  description = "CloudWatch Log Group for remediation execution logs"
  value       = aws_cloudwatch_log_group.remediation_logs.name
}

output "eventbridge_rule_name" {
  description = "EventBridge rule name monitoring WAFv2 UpdateWebACL drift"
  value       = aws_cloudwatch_event_rule.waf_drift_rule.name
}
