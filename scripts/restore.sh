#!/bin/bash
# Restores readings into an empty database. Without a file, uses the newest backup.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

FILE="${2:-}"

if [[ -z "$FILE" && "$ENVIRONMENT" == "local" ]]; then
  FILE=$(find backups -name 'local-*.dump' | sort | tail -n 1)
elif [[ -z "$FILE" ]]; then
  NAME=$(az storage blob list --container-name "$CONTAINER" --prefix "$ENVIRONMENT-" \
    --account-name "$STORAGE_ACCOUNT" --auth-mode login --query "sort([].name)[-1]" -o tsv)
  if [[ -n "$NAME" ]]; then
    mkdir -p backups
    FILE="backups/$NAME"
    az storage blob download --name "$NAME" --file "$FILE" --overwrite \
      --container-name "$CONTAINER" --account-name "$STORAGE_ACCOUNT" --auth-mode login -o none
  fi
fi

if [[ ! -s "$FILE" ]]; then
  echo "No backup found for $ENVIRONMENT" >&2
  exit 1
fi

COUNT='psql -At -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*) FROM readings"'

ROWS=$(in_db "$COUNT" < /dev/null)
if [[ "$ROWS" != "0" ]]; then
  echo "Table readings already has $ROWS rows, refusing to restore" >&2
  exit 1
fi

in_db 'pg_restore --data-only --single-transaction --exit-on-error -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < "$FILE"
echo "Restored $(in_db "$COUNT" < /dev/null) readings from $FILE"
