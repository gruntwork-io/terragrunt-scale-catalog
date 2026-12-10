include "root" {
  path = find_in_parent_folders("root.hcl")
}

exclude {
  if      = try(values.exclude_if, false)
  no_run  = try(values.exclude_no_run, false)
  actions = ["all"]
}

terraform {
  source = "../../../..//modules/aws/iam-openid-connect-provider"

  update_source_with_cas = true
}

locals {
  // Optional: the ARN of an existing OIDC provider to import. Missing behaves like empty: no import.
  import_arn = try(values.import_arn, "")
}

generate "import" {
  disable   = local.import_arn == ""
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = aws_iam_openid_connect_provider.identity_provider
  id = "${local.import_arn}"
}
EOF
}


inputs = {
  url            = values.url
  client_id_list = values.client_id_list

  tags = try(values.tags, {})
}
