# IAM Role Policy Attachment Handoff Module

## Overview

This OpenTofu module hands a role-policy attachment from the [IAM Role Policy Attachment Module](../iam-role-policy-attachment/) over to the [IAM Policy Module](../iam-policy/) without detaching the policy from the role. It creates nothing. It only removes the attachment from its state and leaves it in AWS.

Point a unit that used the IAM Role Policy Attachment Module at this module, keeping the unit's path and so its state. On its next apply, the attachment leaves that state, and the IAM Policy Module, given `role_name`, manages it from then on. Once the state is empty, the module does nothing.

## Why

The [IAM Policy Module](../iam-policy/#policy-naming) names each policy after a hash of its content, so a policy change creates a new policy and deletes the old one. AWS refuses to delete a policy that is still attached (`DeleteConflict`). When the attachment is in a separate state, nothing detaches the old policy, so the apply fails and the attachment is never moved to the new policy. With the attachment in the same state as the policy, one apply attaches the new policy, detaches the old one and deletes it.

To move the attachment between states without a gap in the role's permissions, the old state has to forget it rather than destroy it. Do not leave the old unit's state with an empty configuration: that plans a destroy of the attachment, which detaches the policy and takes the role's permissions away. Do not remove the old unit either. Plain Terragrunt leaves a removed unit's state behind untouched, but Gruntwork Pipelines may destroy what it holds, with the same result.

## Usage

```hcl
terraform {
  source = "github.com/gruntwork-io/terragrunt-scale-catalog//modules/aws/iam-role-policy-attachment-handoff?ref=<version>"
}
```

The [`iam-role-policy-attachment-handoff` unit](../../../units/aws/oidc/iam-role-policy-attachment-handoff/) wraps this module.

Make this switch in the same change that gives the IAM Policy Module its `role_name`, and in a change that does not also edit the policy document. If the policy changes in the same apply, the IAM Policy Module tries to delete the old policy while the old attachment, which it does not manage, still holds it.

## Inputs

This module has no inputs.

## Outputs

This module has no outputs.

## Requirements

OpenTofu or Terraform 1.10 or later. The module needs `lifecycle { destroy = false }` in a `removed` block, which OpenTofu accepts from 1.10, and `required_version` asks for 1.10 of either tool. On an older version, every run of the unit fails at `init` until you upgrade.

## Related Resources

- [IAM Policy Module](../iam-policy/) - Creates the policy and, with `role_name`, manages the attachment
- [IAM Role Policy Attachment Module](../iam-role-policy-attachment/) - The module whose attachment this hands over
