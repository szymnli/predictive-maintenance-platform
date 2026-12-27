# Shared helpers for backup.sh and restore.sh. Run them from the repository root.

if [[ ! "${1:-}" =~ ^(local|dev|stage|prod)$ ]]; then
  echo "Usage: $0 <local|dev|stage|prod> [file]" >&2
  exit 1
fi

ENVIRONMENT="$1"
STORAGE_ACCOUNT=$(sed -n 's/.*storage_account_name *= *"\(.*\)"/\1/p' infra/envs/dev/backend.tf)
CONTAINER="backups"

if [[ "$ENVIRONMENT" != "local" ]]; then
  HOST=$(terraform -chdir="infra/envs/$ENVIRONMENT" output -raw public_ip)
fi

# Runs a shell command inside the database container, on the laptop or on the VM.
in_db() {
  if [[ "$ENVIRONMENT" == "local" ]]; then
    docker compose exec -T db sh -c "$1"
  else
    ssh "pdmadmin@$HOST" "cd /opt/pdm && sudo docker compose exec -T db sh -c '$1'"
  fi
}
