#!/bin/bash
# Saves the readings table to backups/ and, for Azure environments, to Blob Storage.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

umask 077
mkdir -p backups
FILE="backups/$ENVIRONMENT-$(date -u +%Y%m%dT%H%M%SZ).dump"

in_db 'pg_dump --format=custom --data-only --table=readings -U "$POSTGRES_USER" "$POSTGRES_DB"' > "$FILE.part"
mv "$FILE.part" "$FILE"
echo "Saved $FILE ($(wc -c < "$FILE") bytes)"

if [[ "$ENVIRONMENT" != "local" ]]; then
  az storage container create --name "$CONTAINER" \
    --account-name "$STORAGE_ACCOUNT" --auth-mode login -o none
  az storage blob upload --file "$FILE" --name "$(basename "$FILE")" \
    --container-name "$CONTAINER" --account-name "$STORAGE_ACCOUNT" --auth-mode login -o none
  echo "Uploaded to container $CONTAINER"
fi
