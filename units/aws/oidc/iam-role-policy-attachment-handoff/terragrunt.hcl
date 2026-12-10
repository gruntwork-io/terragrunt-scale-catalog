include "root" {
  path = find_in_parent_folders("root.hcl")
}

// Use at the old attachment unit's path, and keep it: emptying it would detach the policy, and
// removing it may.
terraform {
  source = "../../../..//modules/aws/iam-role-policy-attachment-handoff"

  update_source_with_cas = true
}
