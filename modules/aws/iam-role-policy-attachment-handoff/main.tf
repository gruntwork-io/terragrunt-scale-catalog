// Forgets the attachment without detaching the policy. Keep the unit that uses this, and its path:
// emptying it would detach the policy, and removing it may.
removed {
  from = aws_iam_role_policy_attachment.arn_policy_attachments_for_role

  lifecycle {
    destroy = false
  }
}
