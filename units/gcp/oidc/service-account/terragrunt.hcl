include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../..//modules/gcp/service-account"

  update_source_with_cas = true
}

locals {
  // Optional: whether to import the existing service account rather than create it.
  // Missing behaves like false: no import.
  import_existing = try(values.import_existing, false)
}

generate "import" {
  disable   = local.import_existing ? false : true
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
import {
  to = google_service_account.service_account
  id = "projects/$${var.project_id}/serviceAccounts/$${var.account_id}@$${var.project_id}.iam.gserviceaccount.com"
}
EOF
}

inputs = {
  project_id   = values.project_id
  account_id   = values.account_id
  display_name = values.display_name

  description = try(values.description, null)
  disabled    = try(values.disabled, false)
}
