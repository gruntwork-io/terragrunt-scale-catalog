# IAM Policy Module

## Overview

This OpenTofu module creates an AWS IAM policy and, optionally, attaches it to an IAM role. IAM policies define permissions that can be attached to IAM roles, users, or groups. This module is commonly used to create policies for OIDC-authenticated CI/CD pipelines.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| name | The name of the IAM policy. The module appends a content hash: see [Policy Naming](#policy-naming) | `string` | n/a | yes |
| policy | The JSON policy document | `string` | n/a | yes |
| path | The path for the IAM policy | `string` | `"/"` | no |
| description | The description of the IAM policy | `string` | `""` | no |
| tags | Tags to apply to the IAM policy | `map(string)` | `{}` | no |
| role_name | The name of an IAM role to attach the policy to. Leave `null` or empty to create the policy only | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| arn | The ARN of the IAM policy |
| name | The name of the IAM policy, including the content hash suffix |

## Policy Naming

The policy is named `<name>-<hash>`, where `<hash>` is the first 8 characters of the SHA-256 of `policy`. A change to the policy document therefore creates a new policy instead of a new version of the old one, so the policy never reaches the AWS limit of 5 versions. The policy uses `create_before_destroy`: the new policy exists before the old one is deleted.

## Attaching the Policy to a Role

Set `role_name` to attach the policy to a role. Do this rather than attaching the policy in a separate module or state, such as the [IAM Role Policy Attachment Module](../iam-role-policy-attachment/).

AWS refuses to delete a policy that is still attached (`DeleteConflict`). When the attachment is in this module, a policy change runs in one plan: OpenTofu creates the new policy, attaches it, detaches the old policy and then deletes it, and the role keeps its permissions throughout. When the attachment is in another state, the old policy is still attached when this module tries to delete it, and the apply fails.

If the role already has the policy attached, the module adopts that attachment when it creates it, because AWS accepts attaching a policy twice. To import an attachment instead, the address is `aws_iam_role_policy_attachment.attachment[0]` and the ID is `<role-name>/<policy-arn>`.

## Policy Best Practices

### 1. Principle of Least Privilege

Grant only the minimum permissions required:

```hcl
# Good: Specific permissions
policy = jsonencode({
  Statement = [{
    Effect   = "Allow"
    Action   = ["s3:GetObject", "s3:PutObject"]
    Resource = "arn:aws:s3:::specific-bucket/*"
  }]
})

# Bad: Overly permissive
policy = jsonencode({
  Statement = [{
    Effect   = "Allow"
    Action   = "*"
    Resource = "*"
  }]
})
```

### 2. Use Conditions

Add conditions to further restrict access:

```hcl
policy = jsonencode({
  Statement = [{
    Effect   = "Allow"
    Action   = "s3:*"
    Resource = "arn:aws:s3:::my-bucket/*"
    Condition = {
      StringEquals = {
        "aws:PrincipalOrgID" = "o-xxxxxxxxxx"
      }
    }
  }]
})
```

### 3. Separate Plan and Apply Policies

Use different policies for read-only (plan) and write (apply) operations:

- **Plan Policy**: Read-only access (Describe*, Get*, List*)
- **Apply Policy**: Full access needed to create/update/delete resources

## Related Resources

- [IAM OIDC Role Module](../iam-oidc-role/) - Roles that policies can be attached to
- [IAM Role Policy Attachment Module](../iam-role-policy-attachment/) - Attach a policy to a role in a separate state (prefer `role_name` for policies from this module)
- [IAM Role Policy Attachment Handoff Module](../iam-role-policy-attachment-handoff/) - Hand an attachment from the IAM Role Policy Attachment Module over to this module

## References

- [AWS IAM Policy Documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies.html)
- [IAM Policy Elements Reference](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_elements.html)
- [AWS Policy Generator](https://awspolicygen.s3.amazonaws.com/policygen.html)
