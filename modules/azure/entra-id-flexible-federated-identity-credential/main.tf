locals {
  federated_identity_credential_body = {
    name      = var.display_name
    issuer    = var.issuer
    audiences = var.audiences
    claimsMatchingExpression = {
      value           = var.claims_matching_expression_value
      languageVersion = 1
    }
  }
}

resource "null_resource" "flexible_federated_identity_credential" {
  # graph_endpoint is a trigger only when set, so credentials created without it keep their triggers.
  # A destroy-time provisioner can read only self, so the endpoint has to live here to reach it.
  triggers = merge(
    {
      application_id = var.application_id
      display_name   = var.display_name
      body_json      = jsonencode(local.federated_identity_credential_body)
    },
    var.microsoft_graph_endpoint == null ? {} : { graph_endpoint = trimsuffix(var.microsoft_graph_endpoint, "/") },
  )

  # Without graph_endpoint, Microsoft Graph is the Azure CLI's cloud's: graph.microsoft.com in Azure
  # public, graph.microsoft.us in Azure Government. --resource makes az rest request a token for it.
  provisioner "local-exec" {
    when        = create
    interpreter = ["bash", "-c"]
    command     = <<EOT
      set -euo pipefail
      GRAPH='${lookup(self.triggers, "graph_endpoint", "")}'
      if [ -z "$GRAPH" ]; then GRAPH=$(az cloud show --query endpoints.microsoftGraphResourceId -o tsv); fi
      GRAPH=$(printf '%s' "$GRAPH" | sed 's:/*$::')
      az rest --method post \
              --resource "$GRAPH" \
              --url "$GRAPH/beta${self.triggers.application_id}/federatedIdentityCredentials" \
              --headers 'Content-Type=application/json' \
              --body "${replace(self.triggers.body_json, "\"", "\\\"")}"
    EOT
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-c"]
    command     = <<EOT
      set -euo pipefail
      GRAPH='${lookup(self.triggers, "graph_endpoint", "")}'
      if [ -z "$GRAPH" ]; then GRAPH=$(az cloud show --query endpoints.microsoftGraphResourceId -o tsv); fi
      GRAPH=$(printf '%s' "$GRAPH" | sed 's:/*$::')
      CREDENTIAL_ID=$(
        az rest --method get \
          --resource "$GRAPH" \
          --url "$GRAPH/beta${self.triggers.application_id}/federatedIdentityCredentials" \
          --query "value[?name=='${self.triggers.display_name}'].id" -o tsv
      )

      az rest --method delete \
        --resource "$GRAPH" \
        --url "$GRAPH/beta${self.triggers.application_id}/federatedIdentityCredentials/$CREDENTIAL_ID"
    EOT
  }
}
