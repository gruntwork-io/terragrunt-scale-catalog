# IAM Role Policy Attachment Handoff Module

## Overview

This OpenTofu module hands a role-policy attachment from the [IAM Role Policy Attachment Module](../iam-role-policy-attachment/) over to the [IAM Policy Module](../iam-policy/), which manages it once given `role_name`. It removes the attachment from its state without detaching the policy, and creates nothing.

Switch the attachment unit's source to the [`iam-role-policy-attachment-handoff` unit](../../../units/aws/oidc/iam-role-policy-attachment-handoff/), which wraps this module. Keep that unit and its path afterwards: emptying it would detach the policy, and removing it may.

## Requirements

OpenTofu or Terraform 1.10 or later.
