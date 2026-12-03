data "archive_file" "waf_remediate_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda_function.py"
  output_path = "${path.module}/waf_remediate.zip"
}

# 1. Explicit CloudWatch Log Group with 7-day retention
resource "aws_cloudwatch_log_group" "remediation_logs" {
  name              = "/aws/lambda/de-project-waf-remediate"
  retention_in_days = 7

  tags = {
    Name = "DE-Project-WAF-Remediation-Logs"
  }
}

# 2. Least-Privilege IAM Role for Lambda Auto-Remediation
resource "aws_iam_role" "remediation_role" {
  name = "de-project-waf-remediation-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "DE-Project-WAF-Remediation-Role"
  }
}

data "aws_caller_identity" "current" {}

resource "aws_iam_role_policy" "remediation_policy" {
  name = "de-project-waf-remediation-policy"
  role = aws_iam_role.remediation_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchLogging"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.remediation_logs.arn}:*"
      },
      {
        Sid    = "AllowWAFv2ReadAndRestore"
        Effect = "Allow"
        Action = [
          "wafv2:GetWebACL",
          "wafv2:UpdateWebACL"
        ]
        Resource = [
          var.web_acl_arn,
          "arn:aws:wafv2:*:${data.aws_caller_identity.current.account_id}:regional/managedruleset/*/*"
        ]
      }
    ]
  })
}

# 3. Serverless Remediation Function (Phase 7)
resource "aws_lambda_function" "waf_remediate" {
  filename         = data.archive_file.waf_remediate_zip.output_path
  function_name    = "de-project-waf-remediate"
  role             = aws_iam_role.remediation_role.arn
  handler          = "lambda_function.lambda_handler"
  source_code_hash = data.archive_file.waf_remediate_zip.output_base64sha256
  runtime          = "python3.12"
  timeout          = 30

  environment {
    variables = {
      WEB_ACL_NAME          = var.web_acl_name
      WEB_ACL_ID            = var.web_acl_id
      WEB_ACL_SCOPE         = "REGIONAL"
      REMEDIATION_ROLE_NAME = aws_iam_role.remediation_role.name
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.remediation_logs,
    aws_iam_role_policy.remediation_policy,
  ]

  tags = {
    Name = "DE-Project-WAF-Remediate"
  }
}

# 4. EventBridge Rule: Detect WAF WebACL Configuration Drift via CloudTrail
resource "aws_cloudwatch_event_rule" "waf_drift_rule" {
  name        = "de-project-waf-drift-detection"
  description = "Detects manual UpdateWebACL modifications on de-project-web-acl"

  event_pattern = jsonencode({
    source      = ["aws.wafv2"]
    detail-type = ["AWS API Call via CloudTrail"]
    detail = {
      eventSource = ["wafv2.amazonaws.com"]
      eventName   = ["UpdateWebACL"]
      requestParameters = {
        name = [var.web_acl_name]
      }
    }
  })

  tags = {
    Name = "DE-Project-WAF-Drift-Rule"
  }
}

resource "aws_cloudwatch_event_target" "lambda_target" {
  rule      = aws_cloudwatch_event_rule.waf_drift_rule.name
  target_id = "WAFRemediationLambda"
  arn       = aws_lambda_function.waf_remediate.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.waf_remediate.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.waf_drift_rule.arn
}
