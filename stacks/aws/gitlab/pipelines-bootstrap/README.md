# AWS GitLab Pipelines Bootstrap Stack

> **Deprecated.** [`pipelines-identity`](../pipelines-identity) is an exact copy of this stack under a new name. To switch, change `pipelines-bootstrap` to `pipelines-identity` in your stack's `source`. Nothing else changes. This old stack named `pipelines-bootstrap` will be removed in the next major version.

## Overview

This Terragrunt stack bootstraps AWS infrastructure for GitLab CI with OIDC authentication. It creates all necessary AWS resources to enable secure, keyless authentication from GitLab CI pipelines to your AWS account for [Gruntwork Pipelines](https://www.gruntwork.io/platform/pipelines).

## What This Stack Creates

### OIDC Provider

- IAM OpenID Connect provider for GitLab CI

### Plan Role (Read-Only Operations)

- IAM role for running Terragrunt plans
- Uses `StringLike` condition (allows any branch/tag on a given project to assume the role)
- Default IAM policy for read-only operations (state-only access by default)

### Apply Role (Read-Write Operations)

- IAM role for running Terragrunt applies & destroys
- Uses `StringEquals` condition (only specified branch)
- IAM policy that allows for S3 state bucket access
- Default IAM policy for resource management (state-only access by default)

## Usage

Read the [official Gruntwork Pipelines installation guide](https://docs.gruntwork.io/2.0/docs/pipelines/installation/addingnewrepo) for usage instructions.

## Upgrading

### Policy attachments move into the policy units

Earlier versions attached each IAM policy to its role in a separate unit, `oidc/{plan,apply}/iam-role-policy-attachment`, with its own state. Since v1.11.1 the name of each policy includes a hash of its content, so a change to the plan or apply policy creates a new policy and deletes the old one. With the attachment in another state, nothing detached the old policy first: AWS refused the delete with `DeleteConflict`, Terragrunt skipped the attachment unit, and the role kept the old policy.

Now the policy units, `oidc/{plan,apply}/iam-policy`, attach the policy to the role themselves, in the same state. A policy change attaches the new policy, detaches the old one and deletes it in a single apply, and the role keeps its permissions throughout. The attachment units keep their paths, and so their state, but now only hand their attachment over: they remove it from their state and leave it attached to the role.

Before you upgrade:

- **Use OpenTofu or Terraform 1.10 or later.** The attachment units need it for the handoff. On an older version, every run of the stack fails at `init` of those units until you upgrade the tool.
- **Upgrade in a commit that does not also change the plan or apply policy**, whether through `plan_iam_policy`, `apply_iam_policy`, `bootstrap_iam_policy` or a value the policies are built from, such as `state_bucket_name`. After that upgrade is applied, a policy change applies in a single run.
- **Check whether the last apply of this stack failed with `DeleteConflict`**, or whether you are on a version before v1.11.1. If so, read the next section first.

The values `plan_iam_role_policy_attachment_import_arn` and `apply_iam_role_policy_attachment_import_arn` are now accepted and ignored: the policy units adopt the existing attachments without an import.

### Upgrading with a pending `DeleteConflict`, or from before v1.11.1

If the last apply failed with `DeleteConflict`, each role still has its old policy attached, and the new policy exists but is not attached. Upgrading from a version before v1.11.1 renames both policies, so its first apply runs into the same conflict. There are two ways through.

**Upgrade, then detach the old policy (recommended, no permission gap).** Upgrade directly, in a commit that changes nothing else, and apply. That first apply fails once with `DeleteConflict`. Then follow [Recovering after the upgrade](#recovering-after-the-upgrade). The roles keep their permissions throughout. Coming from a version before v1.11.1, this is the way to upgrade.

**Or finish a pending `DeleteConflict` before you upgrade.** On the version you have, run two passes that carry on past the error, from the directory that holds your `terragrunt.stack.hcl`:

```bash
terragrunt run --all apply --queue-ignore-errors
terragrunt run --all apply --queue-ignore-errors
```

In the first pass the policy units fail again, but the attachment units still run and move each role to its new policy. The second pass deletes the old policies, and the upgrade then needs no manual step.

- **Each role is briefly without permissions.** The old attachment unit detaches the old policy before it attaches the new one. Run the passes when no pipeline jobs are running: a job that runs at that moment fails.
- **Run them with credentials that do not come from the apply role**, such as an administrator's. If the apply role ran them, it could detach its own policy and then be refused the attach. That leaves the apply role with no permissions, and only an administrator can repair it.
- **Run them before you upgrade.** After the upgrade nothing manages the old attachments, so these passes no longer recover.

### Recovering after the upgrade

If you upgraded while a `DeleteConflict` was pending, or from a version before v1.11.1, the first apply after the upgrade fails with `DeleteConflict`. The policy unit attaches the new policy to the role, then cannot delete the old one, which the forgotten attachment still holds. Until you detach the old policy, the role holds both policies, so any permission that the policy change meant to remove is still granted.

In each affected account, list the policies attached to both roles:

```bash
prefix=pipelines # your oidc_resource_prefix
for role in "$prefix-plan" "$prefix-apply"; do
  echo "$role:"
  aws iam list-attached-role-policies --role-name "$role" \
    --query "AttachedPolicies[?starts_with(PolicyName, '$role')].PolicyArn" --output text | tr '\t' '\n'
done
```

A role that needs the fix lists two policies, in no fixed order. After a pending `DeleteConflict` on v1.11.1 or later, both are named `<role>-<hash>`, with different hashes. Coming from a version before v1.11.1, the old one is the plain `<role>`, with no hash.

To tell them apart, ask the policy units which policy they manage. With credentials that can read the stack's state, run this from the directory that holds your `terragrunt.stack.hcl`:

```bash
terragrunt stack generate
terragrunt stack output
```

The `arn` under `plan_iam_policy` is the plan role's new policy, and the `arn` under `apply_iam_policy` is the apply role's. They sit under the name of your stack block, such as `pipelines_identity`. The failed apply recorded the new policy as the unit's current policy, and kept the old one only to delete it. The old policy is the other one the role lists. It is also the one the `DeleteConflict` error names, if you still have that error. As a second check, the new policy is the one created later:

```bash
aws iam get-policy --policy-arn <policy-arn> --query Policy.CreateDate --output text
```

From each role that lists both, detach the old policy, and only that one: it is not the unit's `arn`, and it is named `<role>` or `<role>-` followed by 8 hexadecimal characters. Leave any other policy the role lists alone:

```bash
aws iam detach-role-policy --role-name <role> --policy-arn <old-policy-arn>
```

If a role lists only the old policy, its new policy is not attached yet: run apply again first, and list the policies again before you detach anything. If a role lists only the new policy, it has nothing to detach. Never detach a role's only policy: that leaves the role with no permissions.

Once the old policies are detached, apply again: the policy units delete them.

## Values

### Required

| Name | Description | Example |
|------|-------------|---------|
| `state_bucket_name` | S3 bucket for OpenTofu state | `my-tofu-state` |
| `gitlab_group_name` | GitLab group name | `my-group` |
| `gitlab_project_name` | GitLab project name | `infrastructure` |

### Optional

| Name | Description | Default |
|------|-------------|---------|
| `oidc_resource_prefix` | Prefix for IAM resources | `pipelines` |
| `gitlab_server_domain` | GitLab server domain | `gitlab.com` |
| `oidc_provider_url` | Full OIDC provider URL | `https://gitlab.com` |
| `client_id_list` | OIDC client IDs | `["https://gitlab.com"]` |
| `deploy_branch` | Branch allowed to apply | `main` |
| `sub_key` | Subject claim key | `gitlab.com:sub` |
| `sub_plan_value` | Subject for plan role (wildcard) | `project_path:GROUP/PROJECT:*` |
| `sub_apply_value` | Subject for apply role (specific) | `project_path:GROUP/PROJECT:ref_type:branch:ref:main` |
| `bootstrap_iam_policy` | Policy profile to load (`default` or `restrictive`) | `default` |
| `plan_iam_policy` | Custom plan policy JSON | See default below |
| `apply_iam_policy` | Custom apply policy JSON | See default below |
| `max_session_duration` | Maximum session duration in seconds for the plan and apply roles | `43200` (12 hours) |
| `plan_max_session_duration` | Maximum session duration in seconds for the plan role | `max_session_duration` |
| `apply_max_session_duration` | Maximum session duration in seconds for the apply role | `max_session_duration` |

### Default IAM Policies

The stack ships with two IAM policy profiles:

- `default` (more permissive): `default_plan_iam_policy.json` and `default_apply_iam_policy.json`
- `restrictive` (S3 state access only): `restrictive_plan_iam_policy.json` and `restrictive_apply_iam_policy.json`

Set `bootstrap_iam_policy = "restrictive"` if you only want S3 state access. Override `plan_iam_policy` or `apply_iam_policy` values to supply custom JSON if needed.

Both policy profiles automatically template the `state_bucket_name`, for example in the restrictive plan policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCreateAndListS3ActionsOnSpecifiedBucket",
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket",
        "s3:GetBucketVersioning",
        "s3:GetBucketAcl",
        "s3:GetBucketLogging",
        "s3:CreateBucket",
        "s3:PutBucketPublicAccessBlock",
        "s3:PutBucketTagging",
        "s3:PutBucketPolicy",
        "s3:PutBucketVersioning",
        "s3:PutEncryptionConfiguration",
        "s3:PutBucketAcl",
        "s3:PutBucketLogging",
        "s3:GetEncryptionConfiguration",
        "s3:GetBucketPolicy",
        "s3:GetBucketPublicAccessBlock",
        "s3:PutLifecycleConfiguration",
        "s3:PutBucketOwnershipControls"
      ],
      "Resource": "arn:aws:s3:::YOUR-STATE-BUCKET"
    },
    {
      "Sid": "AllowGetAndPutS3ActionsOnSpecifiedBucketPath",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject"
      ],
      "Resource": "arn:aws:s3:::YOUR-STATE-BUCKET/*"
    }
  ]
}
```

**Note**: The `default` profile grants broad access suitable for bootstrapping infrastructure. Carefully review and scope these permissions before enabling in production.

## GitLab Subject Claim Formats

### Any Branch or Tag

```text
project_path:my-group/my-project:*
```

### Specific Branch

```text
project_path:my-group/my-project:ref_type:branch:ref:main
```

## Security Considerations

### Branch Protection

The apply role is restricted to the `deploy_branch` (default: `main`). Ensure you have protected branch rules:

- Require merge request approvals
- Require that status checks pass
- Restrict who can push

### Least Privilege

The default policies only grant S3 state access.

Only add the permissions you need, and only on the resources each role needs to access (read-only for plan, read-write for apply).

## Stack Architecture

```mermaid
flowchart TD
    A[GitLab CI Pipeline] -->|1. Request OIDC token| B[GitLab]
    B -->|2. Issue JWT with sub, aud claims| A
    A -->|3. Call AWS STS with token| C[IAM OIDC Provider]

    subgraph AWS["AWS Account"]
        C[IAM OIDC Provider<br/>gitlab.com or self-managed<br/>Validates token signature]
        C -->|Token validated| D[Plan Role]
        C -->|Token validated| E[Apply Role]

        D[Plan Role - Any Branch<br/>StringLike: project_path:group/project:*<br/>Read-only + S3 state access]
        E[Apply Role - Main Branch Only<br/>StringEquals: project_path:group/project:ref_type:branch:ref:main<br/>Write access + S3 state access]

        D --> F[S3 State Bucket]
        E --> F[S3 State Bucket]
        F[S3 State Bucket<br/>OpenTofu state files]
    end
```

## Outputs

| Name | Description |
|------|-------------|
| apply_iam_policy.arn | ARN of the IAM policy for apply role |
| apply_iam_role.arn | ARN of the IAM role for apply operations |
| apply_iam_role.name | Name of the IAM role for apply operations |
| oidc_provider.arn | ARN of the GitLab CI OIDC provider |
| plan_iam_policy.arn | ARN of the IAM policy for plan role |
| plan_iam_role.arn | ARN of the IAM role for plan operations |
| plan_iam_role.name | Name of the IAM role for plan operations |

## Related Documentation

- [GitLab CI/CD with AWS](https://docs.gitlab.com/ee/ci/cloud_services/aws/)
