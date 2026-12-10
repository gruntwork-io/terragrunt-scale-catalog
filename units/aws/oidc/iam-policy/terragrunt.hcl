include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/aws/iam-policy"

  update_source_with_cas = true
}

locals {
  // New name on purpose: older stacks pass iam_role_config_path while a separate unit attaches.
  attach_to_iam_role_config_path = try(values.attach_to_iam_role_config_path, null)
  attach_to_role                 = local.attach_to_iam_role_config_path != null && local.attach_to_iam_role_config_path != ""

  import_arn = try(values.import_arn, "")
}

generate "import" {
  disable   = local.import_arn == ""
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = aws_iam_policy.policy
  id = "${local.import_arn}"
}
EOF
}

dependency "iam_role" {
  enabled     = local.attach_to_role
  config_path = local.attach_to_role ? local.attach_to_iam_role_config_path : ""

  mock_outputs = {
    name = try(values.mock_iam_role_name, "mock-role")
  }
}

inputs = {
  name   = values.name
  policy = values.policy

  role_name = local.attach_to_role ? dependency.iam_role.outputs.name : null

  tags = try(values.tags, {})
}
