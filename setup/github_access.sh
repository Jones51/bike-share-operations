#!/usr/bin/env bash
# Lets GitHub Actions open the database firewall for its own address, without a
# stored Azure password. Run once in Azure Cloud Shell (Bash). Safe to run again.
#
# The identity it creates can only read, add and remove firewall rules of one
# server, and only workflows running on the main branch can use it.
set -euo pipefail

RESOURCE_GROUP="proj-bike-share"
SERVER="sql-bike-share-dev-01"
APP_NAME="github-bike-share-operations"
ROLE_NAME="Bike Share SQL Firewall Operator"
# GitHub adds the owner and repository ids for repositories created after 2026-07-15.
SUBJECT="repo:Jones51@19171805/bike-share-operations@1511669931:ref:refs/heads/main"

retry() {  # New Entra and role objects take a while to be visible everywhere.
  for attempt in 1 2 3 4 5 6 7 8; do
    "$@" && return 0
    echo "Waiting for Azure (attempt $attempt of 8)..." >&2
    sleep 15
  done
  return 1
}

subscription_id=$(az account show --query id --output tsv)
tenant_id=$(az account show --query tenantId --output tsv)
group_id="/subscriptions/$subscription_id/resourceGroups/$RESOURCE_GROUP"
server_id=$(az sql server show --resource-group "$RESOURCE_GROUP" --name "$SERVER" --query id --output tsv)

client_id=$(az ad app list --filter "displayName eq '$APP_NAME'" --query "[0].appId" --output tsv)
if [ -z "$client_id" ]; then
  client_id=$(az ad app create --display-name "$APP_NAME" --query appId --output tsv)
fi

principal_id=$(az ad sp list --filter "appId eq '$client_id'" --query "[0].id" --output tsv)
if [ -z "$principal_id" ]; then
  retry az ad sp create --id "$client_id" --output none
  principal_id=$(az ad sp show --id "$client_id" --query id --output tsv)
fi

credential=$(az ad app federated-credential list --id "$client_id" --query "[?name=='github-main'].name" --output tsv)
if [ -z "$credential" ]; then
  retry az ad app federated-credential create --id "$client_id" --output none --parameters "{
    \"name\": \"github-main\",
    \"issuer\": \"https://token.actions.githubusercontent.com\",
    \"subject\": \"$SUBJECT\",
    \"audiences\": [\"api://AzureADTokenExchange\"]
  }"
fi

role=$(az role definition list --custom-role-only true --resource-group "$RESOURCE_GROUP" --name "$ROLE_NAME" --query "[0].name" --output tsv)
if [ -z "$role" ]; then
  az role definition create --output none --role-definition "{
    \"Name\": \"$ROLE_NAME\",
    \"Description\": \"Read, add and remove the firewall rules of the Bike Share SQL server.\",
    \"Actions\": [
      \"Microsoft.Sql/servers/firewallRules/read\",
      \"Microsoft.Sql/servers/firewallRules/write\",
      \"Microsoft.Sql/servers/firewallRules/delete\"
    ],
    \"AssignableScopes\": [\"$group_id\"]
  }"
fi

assigned=$(az role assignment list --assignee "$principal_id" --scope "$server_id" --query "[?roleDefinitionName=='$ROLE_NAME'].id" --output tsv)
if [ -z "$assigned" ]; then
  retry az role assignment create --output none --role "$ROLE_NAME" --scope "$server_id" \
    --assignee-object-id "$principal_id" --assignee-principal-type ServicePrincipal
fi

cat <<TEXT

Done. Save these as repository secrets in GitHub:
AZURE_CLIENT_ID        $client_id
AZURE_TENANT_ID        $tenant_id
AZURE_SUBSCRIPTION_ID  $subscription_id
TEXT
