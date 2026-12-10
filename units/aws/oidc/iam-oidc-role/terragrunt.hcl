include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/aws/iam-oidc-role"

  update_source_with_cas = true
}

locals {
  // Optional: whether to import the existing role of this name rather than create it.
  // Missing behaves like false: no import.
  import_existing = try(values.import_existing, false)
}

generate "import" {
  disable   = local.import_existing ? false : true
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = aws_iam_role.role
  id = var.name
}
EOF
}

dependency "iam_openid_connect_provider" {
  config_path = values.iam_openid_connect_provider_config_path

  mock_outputs = {
    arn = try(values.mock_iam_openid_connect_provider_arn, "arn:aws:iam::123456789012:oidc-provider/mock-oidc-provider")
  }
}

inputs = {
  name = values.name

  oidc_provider_arn = dependency.iam_openid_connect_provider.outputs.arn

  condition_operator = try(values.condition_operator, "StringEquals")

  sub_key   = values.sub_key
  sub_value = values.sub_value

  max_session_duration = try(values.max_session_duration, 12 * 60 * 60)
  permissions_boundary = try(values.permissions_boundary, null)
  tags                 = try(values.tags, {})
}
