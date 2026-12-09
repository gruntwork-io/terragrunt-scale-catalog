locals {
  policy_name = "${var.name}-${substr(sha256(var.policy), 0, 8)}"
}

resource "aws_iam_policy" "policy" {
  name        = local.policy_name
  path        = var.path
  description = var.description

  policy = var.policy

  tags = var.tags

  lifecycle {
    create_before_destroy = true
  }
}

// Attaches the policy to a role when role_name is set; null or "" leaves the attachment out. The
// attachment has to live here, in the same state as the policy: a policy-content change renames the
// policy (see policy_name above), and only when both are in one plan can create_before_destroy attach
// the new policy, then detach the old one, then delete it. With the attachment in a separate state,
// nothing detaches the old policy and deleting it fails with DeleteConflict.
resource "aws_iam_role_policy_attachment" "attachment" {
  count = var.role_name == null || var.role_name == "" ? 0 : 1

  role       = var.role_name
  policy_arn = aws_iam_policy.policy.arn

  lifecycle {
    create_before_destroy = true
  }
}
