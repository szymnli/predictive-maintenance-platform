#!/bin/bash
set -euo pipefail

LOCATION="${LOCATION:-germanywestcentral}"
RG="rg-pdm-tfstate"
SA="stpdmtf$(openssl rand -hex 3)"
CONTAINER="tfstate"

echo "Creating resource group $RG..."
az group create \
  --name "$RG" \
  --location "$LOCATION" \
  --tags project=predictive-maintenance-platform managed_by=bootstrap-script \
  -o none

echo "Creating storage account $SA..."
az storage account create \
  --name "$SA" \
  --resource-group "$RG" \
  --location "$LOCATION" \
  --sku Standard_LRS \
  --kind StorageV2 \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false \
  --allow-shared-key-access false \
  -o none

echo "Enabling versioning and soft delete..."
az storage account blob-service-properties update \
  --account-name "$SA" \
  --resource-group "$RG" \
  --enable-versioning true \
  --enable-delete-retention true \
  --delete-retention-days 7 \
  -o none

echo "Granting your account access to blobs..."
SA_ID=$(az storage account show --name "$SA" --resource-group "$RG" --query id -o tsv)
ME=$(az ad signed-in-user show --query id -o tsv)
az role assignment create \
  --assignee-object-id "$ME" \
  --assignee-principal-type User \
  --role "Storage Blob Data Contributor" \
  --scope "$SA_ID" \
  -o none

echo "Waiting for the role assignment to take effect..."
for _ in {1..12}; do
  if az storage container create \
      --name "$CONTAINER" \
      --account-name "$SA" \
      --auth-mode login \
      -o none 2>/dev/null; then
    echo "Done. Storage account name: $SA"
    exit 0
  fi
  sleep 10
done

echo "Role assignment did not propagate in time. Create the container manually." >&2
exit 1
