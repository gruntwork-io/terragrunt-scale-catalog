# Azure + GitLab CI: Subscription Bootstrap Template

Boilerplate template that scaffolds the subscription-level bootstrap configuration for Terragrunt Scale on Azure with GitLab CI.

Rendering this template produces a `{{ .SubscriptionName }}/pipelines-identity/` directory containing a `terragrunt.stack.hcl` that references the [`stacks/azure/gitlab/pipelines-identity`](../../../../stacks/azure/gitlab/pipelines-identity) stack. Applying that stack provisions the Entra ID application, service principal, federated identity credentials, and role assignments that GitLab CI jobs use to authenticate to Azure.

This template is typically pulled in as a dependency of the sibling [`infrastructure-live`](../infrastructure-live) template, but it can also be rendered on its own to add another subscription to an existing Terragrunt Scale repository.

## Usage

```bash
boilerplate \
  --template-url 'github.com/gruntwork-io/terragrunt-scale-catalog//templates/boilerplate/azure/gitlab/subscription?ref=main' \
  --output-folder ./infrastructure-live \
  --var SubscriptionName=prod \
  --var AzureTenantID=00000000-0000-0000-0000-000000000000 \
  --var AzureSubscriptionID=11111111-1111-1111-1111-111111111111 \
  --var StateResourceGroupName=acme-prod-tfstate \
  --var StateStorageAccountName=acmeprodtfstate \
  --var StateStorageContainerName=tfstate \
  --var GitLabGroupName=acme \
  --var GitLabProjectName=infrastructure-live \
  --var GitLabProjectId=12345678 \
  --var AzureLocation=eastus
```

## Variables

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `SubscriptionName` | yes | | Name of the Azure subscription being bootstrapped. |
| `GitLabGroupName` | yes | | GitLab group that owns the project. |
| `GitLabProjectName` | yes | | Project name; only CI jobs in this project may authenticate. |
| `GitLabProjectId` | yes | | Numeric project ID. The plan identity's flexible federated identity credential matches it, because Entra ID requires an immutable claim alongside the name-based `sub`. |
| `AzureLocation` | yes | | Azure region for the subscription's state-backend resources. |
| `DeployBranch` | no | `main` | Branch granted the apply role. |
| `TerragruntScaleCatalogRef` | no | `v1.22.0` | Git ref of this catalog to pin the stack source to. |
| `OIDCResourcePrefix` | no | `pipelines` | Prefix applied to the Entra ID resources. |
| `Issuer` | no | computed | Override for the OIDC issuer URL (useful for self-hosted GitLab). |

The [`.dependencies/azure/subscription`](../../../.dependencies/azure/subscription) dependency also requires these variables (no defaults):

- `AzureTenantID`: Azure tenant ID.
- `AzureSubscriptionID`: Azure subscription ID.
- `StateResourceGroupName`: Resource group for OpenTofu state.
- `StateStorageAccountName`: Storage account for OpenTofu state. Must be globally unique, 3 to 24 characters, lowercase letters and numbers only.
- `StateStorageContainerName`: Storage container for OpenTofu state.

## How It Works

- `boilerplate.yml` declares the variables in the table above and a dependency on [`.dependencies/azure/subscription`](../../../.dependencies/azure/subscription), which contributes `sub.hcl` and the `.gruntwork/environment-<sub>.hcl` file the rendered stack reads.
- `skip_files` excludes this README from the rendered output so the scaffolded repository does not inherit catalog-internal documentation.
