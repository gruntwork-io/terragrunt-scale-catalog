// Hands the attachment that modules/aws/iam-role-policy-attachment managed over to the iam-policy
// module (modules/aws/iam-policy with role_name set), which manages it from now on. The removed
// block takes the attachment out of this state and leaves it in AWS: the policy stays attached to
// the role. An empty configuration in this state would instead plan to destroy the attachment,
// which detaches the policy and takes the role's permissions away.
//
// The address must match the resource in modules/aws/iam-role-policy-attachment/main.tf.
removed {
  from = aws_iam_role_policy_attachment.arn_policy_attachments_for_role

  lifecycle {
    destroy = false
  }
}
