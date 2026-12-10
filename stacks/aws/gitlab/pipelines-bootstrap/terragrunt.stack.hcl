locals {
  // AWS account values
  aws_account_id = values.aws_account_id
  aws_partition  = try(values.aws_partition, "aws")

  // OIDC values
  oidc_resource_prefix = try(values.oidc_resource_prefix, "pipelines")

  gitlab_server_domain = try(values.gitlab_server_domain, "gitlab.com")

  default_issuer = "https://${local.gitlab_server_domain}"

  issuer = try(values.issuer, local.default_issuer)

  gitlab_group_name   = try(values.gitlab_group_name, "")
  gitlab_project_name = try(values.gitlab_project_name, "")

  aud_value = try(values.aud_value, "https://${local.gitlab_server_domain}/${local.gitlab_group_name}")

  default_client_id_list = [
    local.aud_value,
  ]

  client_id_list = try(values.client_id_list, local.default_client_id_list)

  deploy_branch = try(values.deploy_branch, "main")

  sub_key         = try(values.sub_key, "${local.gitlab_server_domain}:sub")
  sub_plan_value  = try(values.sub_plan_value, "project_path:${local.gitlab_group_name}/${local.gitlab_project_name}:*")
  sub_apply_value = try(values.sub_apply_value, "project_path:${local.gitlab_group_name}/${local.gitlab_project_name}:ref_type:branch:ref:${local.deploy_branch}")

  max_session_duration       = try(values.max_session_duration, 12 * 60 * 60)
  plan_max_session_duration  = try(values.plan_max_session_duration, local.max_session_duration)
  apply_max_session_duration = try(values.apply_max_session_duration, local.max_session_duration)

  state_bucket_name = values.state_bucket_name

  terraform_locks_table_name = try(values.terraform_locks_table_name, "terraform-locks")

  bootstrap_iam_policy_prefix = try(values.bootstrap_iam_policy, "default")

  plan_iam_policy_template_path  = "${get_parent_terragrunt_dir()}/${local.bootstrap_iam_policy_prefix}_plan_iam_policy.json"
  apply_iam_policy_template_path = "${get_parent_terragrunt_dir()}/${local.bootstrap_iam_policy_prefix}_apply_iam_policy.json"

  default_plan_iam_policy = templatefile(local.plan_iam_policy_template_path, {
    state_bucket_name          = local.state_bucket_name
    aws_partition              = local.aws_partition
    terraform_locks_table_name = local.terraform_locks_table_name
  })
  default_apply_iam_policy = templatefile(local.apply_iam_policy_template_path, {
    state_bucket_name          = local.state_bucket_name
    aws_partition              = local.aws_partition
    terraform_locks_table_name = local.terraform_locks_table_name
  })

  plan_iam_policy  = try(values.plan_iam_policy, local.default_plan_iam_policy)
  apply_iam_policy = try(values.apply_iam_policy, local.default_apply_iam_policy)

  oidc_provider_import_arn = try(values.oidc_provider_import_arn, "")

  exclude_oidc_provider = try(values.exclude_oidc_provider, false)

  // The iam-policy module names each policy "<name>-<sha256(policy)[:8]>". The import ARNs get the
  // same suffix, unless they already end with it, so they match the real policy name.
  plan_iam_policy_name_suffix  = substr(sha256(local.plan_iam_policy), 0, 8)
  apply_iam_policy_name_suffix = substr(sha256(local.apply_iam_policy), 0, 8)

  plan_iam_role_import_existing  = try(values.plan_iam_role_import_existing, false)
  raw_plan_iam_policy_import_arn = try(values.plan_iam_policy_import_arn, "")
  plan_iam_policy_import_arn = (
    local.raw_plan_iam_policy_import_arn == "" || endswith(local.raw_plan_iam_policy_import_arn, "-${local.plan_iam_policy_name_suffix}")
    ? local.raw_plan_iam_policy_import_arn
    : "${local.raw_plan_iam_policy_import_arn}-${local.plan_iam_policy_name_suffix}"
  )

  apply_iam_role_import_existing  = try(values.apply_iam_role_import_existing, false)
  raw_apply_iam_policy_import_arn = try(values.apply_iam_policy_import_arn, "")
  apply_iam_policy_import_arn = (
    local.raw_apply_iam_policy_import_arn == "" || endswith(local.raw_apply_iam_policy_import_arn, "-${local.apply_iam_policy_name_suffix}")
    ? local.raw_apply_iam_policy_import_arn
    : "${local.raw_apply_iam_policy_import_arn}-${local.apply_iam_policy_name_suffix}"
  )

  // The attachment import values are accepted and ignored: the policy units adopt existing attachments.

  oidc_provider_tags = try(values.oidc_provider_tags, {})
}

// State units

unit "oidc_provider" {
  source = "../../../..//units/aws/oidc/iam-openid-connect-provider"
  path   = "oidc/oidc-provider"

  update_source_with_cas = true

  values = {
    url = local.issuer

    client_id_list = local.client_id_list

    import_arn = local.oidc_provider_import_arn

    tags = local.oidc_provider_tags

    exclude_if     = local.exclude_oidc_provider
    exclude_no_run = local.exclude_oidc_provider
  }
}

unit "plan_iam_role" {
  source = "../../../..//units/aws/oidc/iam-oidc-role"
  path   = "oidc/plan/iam-role"

  update_source_with_cas = true

  values = {
    iam_openid_connect_provider_config_path = "../../oidc-provider"

    // Used to generate accurate mock values; actual values come from dependencies
    mock_iam_openid_connect_provider_arn = "arn:${local.aws_partition}:iam::${local.aws_account_id}:oidc-provider/${local.gitlab_server_domain}"

    name = "${local.oidc_resource_prefix}-plan"

    condition_operator = "StringLike"

    sub_key   = local.sub_key
    sub_value = local.sub_plan_value

    max_session_duration = local.plan_max_session_duration

    import_existing = local.plan_iam_role_import_existing
  }
}

unit "plan_iam_policy" {
  source = "../../../..//units/aws/oidc/iam-policy"
  path   = "oidc/plan/iam-policy"

  update_source_with_cas = true

  values = {
    // Attached in this unit's state, so a policy change replaces the policy in one run.
    attach_to_iam_role_config_path = "../iam-role"

    // Used to generate accurate mock values; actual values come from dependencies
    mock_iam_role_name = "${local.oidc_resource_prefix}-plan"

    name = "${local.oidc_resource_prefix}-plan"

    policy = local.plan_iam_policy

    import_arn = local.plan_iam_policy_import_arn
  }
}

unit "plan_iam_role_policy_attachment" {
  // Hands the attachment over to plan_iam_policy. Keep this unit and its path: emptying it would
  // detach the policy, and removing it may.
  source = "../../../..//units/aws/oidc/iam-role-policy-attachment-handoff"
  path   = "oidc/plan/iam-role-policy-attachment"

  update_source_with_cas = true
}

unit "apply_iam_role" {
  source = "../../../..//units/aws/oidc/iam-oidc-role"
  path   = "oidc/apply/iam-role"

  update_source_with_cas = true

  values = {
    iam_openid_connect_provider_config_path = "../../oidc-provider"

    // Used to generate accurate mock values; actual values come from dependencies
    mock_iam_openid_connect_provider_arn = "arn:${local.aws_partition}:iam::${local.aws_account_id}:oidc-provider/${local.gitlab_server_domain}"

    name = "${local.oidc_resource_prefix}-apply"

    sub_key   = local.sub_key
    sub_value = local.sub_apply_value

    max_session_duration = local.apply_max_session_duration

    import_existing = local.apply_iam_role_import_existing
  }
}

unit "apply_iam_policy" {
  source = "../../../..//units/aws/oidc/iam-policy"
  path   = "oidc/apply/iam-policy"

  update_source_with_cas = true

  values = {
    // Attached in this unit's state, so a policy change replaces the policy in one run.
    attach_to_iam_role_config_path = "../iam-role"

    // Used to generate accurate mock values; actual values come from dependencies
    mock_iam_role_name = "${local.oidc_resource_prefix}-apply"

    name = "${local.oidc_resource_prefix}-apply"

    policy = local.apply_iam_policy

    import_arn = local.apply_iam_policy_import_arn
  }
}

unit "apply_iam_role_policy_attachment" {
  // Hands the attachment over to apply_iam_policy. Keep this unit and its path: emptying it would
  // detach the policy, and removing it may.
  source = "../../../..//units/aws/oidc/iam-role-policy-attachment-handoff"
  path   = "oidc/apply/iam-role-policy-attachment"

  update_source_with_cas = true
}
