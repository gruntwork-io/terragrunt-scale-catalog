include "root" {
  path = find_in_parent_folders("root.hcl")
}

// Takes over the path, and so the state, of a unit that used units/aws/oidc/iam-role-policy-attachment,
// and removes the attachment from that state without detaching the policy. The iam-policy unit, given
// attach_to_iam_role_config_path, manages the attachment from then on. No dependencies and no inputs:
// the module only forgets what the state holds, and does nothing once the state is empty.
terraform {
  source = "../../../..//modules/aws/iam-role-policy-attachment-handoff"

  update_source_with_cas = true
}
