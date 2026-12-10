include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/gcp/service-account-iam-binding"

  update_source_with_cas = true
}

locals {
  // Optional: whether to import the existing workload identity binding rather than create it.
  // Missing behaves like false: no import.
  import_existing = try(values.import_existing, false)
}

generate "import" {
  disable   = local.import_existing ? false : true
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = google_service_account_iam_member.workload_identity_binding
  id = "$${var.service_account_id} roles/iam.workloadIdentityUser $${var.member}"
}
EOF
}

dependency "service_account" {
  config_path = values.service_account_config_path

  mock_outputs = {
    name = try(values.mock_service_account_name, "projects/mock-project/serviceAccounts/mock-sa@mock-project.iam.gserviceaccount.com")
  }

  mock_outputs_merge_strategy_with_state = "shallow"
}

inputs = {
  service_account_id = dependency.service_account.outputs.name
  member             = values.member
}
