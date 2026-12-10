include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/aws/iam-role-policy-attachment"

  update_source_with_cas = true
}

dependency "iam_role" {
  config_path = values.iam_role_config_path

  mock_outputs = {
    name = try(values.mock_iam_role_name, "mock-role")
  }
}

dependency "iam_policy" {
  config_path = values.iam_policy_config_path

  mock_outputs = {
    arn = try(values.mock_iam_policy_arn, "arn:aws:iam::123456789012:policy/mock-policy")
  }
}

locals {
  // Optional: an existing attachment to import, as "<role-name>/<policy-arn>". Missing behaves like
  // empty: no import.
  import_arn = try(values.import_arn, "")
}

generate "import" {
  disable   = local.import_arn == ""
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = aws_iam_role_policy_attachment.arn_policy_attachments_for_role
  id = "${local.import_arn}"
}
EOF
}

inputs = {
  role_name  = dependency.iam_role.outputs.name
  policy_arn = dependency.iam_policy.outputs.arn

  tags = try(values.tags, {})
}
