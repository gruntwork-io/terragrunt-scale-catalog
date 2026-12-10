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

// In the policy's state, so a policy change detaches the old policy before deleting it. In a
// separate state, deleting the old policy fails with DeleteConflict.
resource "aws_iam_role_policy_attachment" "attachment" {
  count = var.role_name == null || var.role_name == "" ? 0 : 1

  role       = var.role_name
  policy_arn = aws_iam_policy.policy.arn

  lifecycle {
    create_before_destroy = true
  }
}
