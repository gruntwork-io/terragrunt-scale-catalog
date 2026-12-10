# Azure + GitHub Actions: Infrastructure-Live Template

Boilerplate template that scaffolds a complete Terragrunt Scale repository for Azure with GitHub Actions.

Rendering this template produces the full repository layout: a root `root.hcl`, the `.gruntwork/` metadata directory, GitHub Actions workflows for plan/apply and (optionally) drift detection, a `.mise.toml`, a `.gitignore`, and the first subscription's pipelines-identity stack.

## Usage

```bash
boilerplate \
  --template-url 'github.com/gruntwork-io/terragrunt-scale-catalog//templates/boilerplate/azure/github/infrastructure-live?ref=main' \
  --output-folder ./infrastructure-live \
  --var SubscriptionName=prod \
  --var AzureTenantID=00000000-0000-0000-0000-000000000000 \
  --var AzureSubscriptionID=11111111-1111-1111-1111-111111111111 \
  --var StateResourceGroupName=acme-prod-tfstate \
  --var StateStorageAccountName=acmeprodtfstate \
  --var StateStorageContainerName=tfstate \
  --var GitHubOrgName=acme \
  --var GitHubRepoName=infrastructure-live \
  --var AzureLocation=eastus
```

## Variables

| Variable | Default | Description |
| --- | --- | --- |
| `IncludeDriftDetection` | `true` | When `false`, skips rendering the drift-detection workflow. |

All variables accepted by the [`subscription`](../subscription) template are accepted here too, since this template depends on it.

Through the [`subscription`](../subscription) template, the [`.dependencies/azure/subscription`](../../../.dependencies/azure/subscription) dependency also requires these variables (no defaults):

- `AzureTenantID`: Azure tenant ID.
- `AzureSubscriptionID`: Azure subscription ID.
- `StateResourceGroupName`: Resource group for OpenTofu state.
- `StateStorageAccountName`: Storage account for OpenTofu state. Must be globally unique, 3 to 24 characters, lowercase letters and numbers only.
- `StateStorageContainerName`: Storage container for OpenTofu state.

## Composed Dependencies

This template renders by combining these dependency templates, in order:

1. [`.dependencies/common`](../../../.dependencies/common) — `.gruntwork/repository.hcl`, `.mise.toml`, `.gitignore`.
2. [`.dependencies/github`](../../../.dependencies/github) — `pipelines.yml` and `pipelines-unlock.yml` workflows.
3. [`.dependencies/github-drift-detection`](../../../.dependencies/github-drift-detection) — drift-detection workflow, skipped when `IncludeDriftDetection` is `false`.
4. [`.dependencies/azure/base`](../../../.dependencies/azure/base) — root `root.hcl` configuring the Azure remote state backend. This layer deliberately comes after `common` because it overrides a subset of `common`'s files.
5. [`../subscription`](../subscription) — the subscription-level pipelines-identity stack for `{{ .SubscriptionName }}`.

After rendering, commit the output, then `cd` into `{{ .SubscriptionName }}/pipelines-identity` and run `terragrunt stack run apply` to provision the OIDC infrastructure.

On Azure, Pipelines does not plan or apply the `pipelines-identity` stacks: the rendered `.gruntwork/repository.hcl` lists `*/pipelines-identity/**` in `ignore_list`. Apply them yourself as a Global Administrator, both the first time and after any change, so the plan identity never needs Microsoft Graph read access. This is Azure only: the AWS and GCP templates do not set an ignore list. `ignore_list` as a list needs Pipelines v4.29.0 or later.

## How It Works

- `boilerplate.yml` declares `IncludeDriftDetection` and the dependency chain above.
- `skip_files` excludes this README from the rendered output so the scaffolded repository does not inherit catalog-internal documentation.
