"""
Phase 7: Event-Driven Auto-Remediation Function (waf-remediate)
Detects configuration drift when baseline AWS WAF v2 rules are removed
and restores them automatically using the AWS WAFv2 API.
"""

import json
import os
import time
import boto3
from botocore.exceptions import ClientError

WEB_ACL_NAME = os.environ["WEB_ACL_NAME"]
WEB_ACL_ID = os.environ["WEB_ACL_ID"]
WEB_ACL_SCOPE = os.environ.get("WEB_ACL_SCOPE", "REGIONAL")
ROLE_NAME = os.environ.get("REMEDIATION_ROLE_NAME", "")

wafv2 = boto3.client("wafv2")

BASELINE_RULES = {
    "AWSManagedRulesCommonRuleSet": {
        "Name": "AWSManagedRulesCommonRuleSet",
        "Priority": 10,
        "OverrideAction": {"None": {}},
        "Statement": {
            "ManagedRuleGroupStatement": {
                "VendorName": "AWS",
                "Name": "AWSManagedRulesCommonRuleSet",
            }
        },
        "VisibilityConfig": {
            "SampledRequestsEnabled": True,
            "CloudWatchMetricsEnabled": True,
            "MetricName": "CommonRuleSetMetric",
        },
    },
    "AWSManagedRulesSQLiRuleSet": {
        "Name": "AWSManagedRulesSQLiRuleSet",
        "Priority": 20,
        "OverrideAction": {"None": {}},
        "Statement": {
            "ManagedRuleGroupStatement": {
                "VendorName": "AWS",
                "Name": "AWSManagedRulesSQLiRuleSet",
            }
        },
        "VisibilityConfig": {
            "SampledRequestsEnabled": True,
            "CloudWatchMetricsEnabled": True,
            "MetricName": "SQLiRuleSetMetric",
        },
    },
    "RateLimitPerIP": {
        "Name": "RateLimitPerIP",
        "Priority": 30,
        "Action": {"Block": {}},
        "Statement": {
            "RateBasedStatement": {
                "Limit": 100,
                "AggregateKeyType": "IP",
            }
        },
        "VisibilityConfig": {
            "SampledRequestsEnabled": True,
            "CloudWatchMetricsEnabled": True,
            "MetricName": "RateLimitPerIPMetric",
        },
    },
}


def _is_self_triggered(event: dict) -> bool:
    """Ignore CloudTrail UpdateWebACL events emitted by this Lambda role."""
    user_identity = event.get("detail", {}).get("userIdentity", {})
    arn = user_identity.get("arn", "")
    issuer_name = (
        user_identity.get("sessionContext", {})
        .get("sessionIssuer", {})
        .get("userName", "")
    )
    return bool(ROLE_NAME and (ROLE_NAME in arn or issuer_name == ROLE_NAME))


def lambda_handler(event, context):
    """Inspect WebACL rules on drift event and restore any missing baseline rule."""
    print(f"[EVENT RECEIVED] {json.dumps(event)}")

    if _is_self_triggered(event):
        print("[SKIP] Self-triggered UpdateWebACL event ignored.")
        return {"status": "skipped", "reason": "self_triggered"}

    for attempt in range(1, 4):
        resp = wafv2.get_web_acl(
            Name=WEB_ACL_NAME,
            Scope=WEB_ACL_SCOPE,
            Id=WEB_ACL_ID,
        )
        web_acl = resp["WebACL"]
        lock_token = resp["LockToken"]
        existing_rules = web_acl.get("Rules", [])
        existing_names = {r["Name"] for r in existing_rules}

        missing_names = [name for name in BASELINE_RULES if name not in existing_names]
        if not missing_names:
            print("[OK] All baseline WAF rules are present. No drift detected.")
            return {"status": "compliant", "missing": []}

        print(f"[DRIFT DETECTED] Missing baseline WAF rule(s): {missing_names}")
        restored_rules = list(existing_rules) + [
            BASELINE_RULES[name] for name in missing_names
        ]
        restored_rules.sort(key=lambda r: r["Priority"])

        update_kwargs = {
            "Name": WEB_ACL_NAME,
            "Scope": WEB_ACL_SCOPE,
            "Id": WEB_ACL_ID,
            "DefaultAction": web_acl["DefaultAction"],
            "Rules": restored_rules,
            "VisibilityConfig": web_acl["VisibilityConfig"],
            "LockToken": lock_token,
        }
        if web_acl.get("Description"):
            update_kwargs["Description"] = web_acl["Description"]

        try:
            wafv2.update_web_acl(**update_kwargs)
            print(
                f"[REMEDIATION SUCCESS] Restored {missing_names} on {WEB_ACL_NAME} "
                f"(attempt {attempt})."
            )
            return {"status": "remediated", "restored": missing_names}
        except ClientError as exc:
            if exc.response["Error"]["Code"] == "WAFOptimisticLockException" and attempt < 3:
                print("[RETRY] LockToken changed concurrently, retrying...")
                time.sleep(1)
                continue
            raise

    return {"status": "failed"}
