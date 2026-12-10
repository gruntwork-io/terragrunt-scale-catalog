include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/aws/iam-policy"

  update_source_with_cas = true
}

locals {
  // Optional: the role unit to attach this policy to. When set, this unit also manages the attachment,
  // in the same state as the policy, so that a policy change attaches the new policy, detaches the old
  // one and deletes it in a single run. When unset, this unit manages the policy only. An existing
  // attachment needs no import: attaching a policy the role already has adopts it.
  //
  // This is a new value on purpose. Earlier stacks passed an unused iam_role_config_path to this unit,
  // and reading that one would start managing attachments that a separate attachment unit still manages.
  attach_to_iam_role_config_path = try(values.attach_to_iam_role_config_path, null)
  attach_to_role                 = local.attach_to_iam_role_config_path != null && local.attach_to_iam_role_config_path != ""

  // Optional: the ARN of an existing policy to import. Missing behaves like empty: no import.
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

// Disabled, with no config path, when no role is given: the unit then has no dependencies, as before.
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

  // Null leaves the attachment out of the module.
  role_name = local.attach_to_role ? dependency.iam_role.outputs.name : null

  tags = try(values.tags, {})
}
