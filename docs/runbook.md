# Runbook

Commands run from the repository root. Replace `dev` with the affected environment.

## Alerts

| Alert | First check |
|---|---|
| NoNewReadings | Is the simulator running? Does `/health` respond? Are requests rejected with 401 or 422? |
| ManyRejectedReadings | API responses by status in Grafana. A single broken sensor usually sends the same impossible value. |
| MachineFailuresRising | Latest readings: which machines report failures? This is a production problem, not a platform problem. |
| ManyDeniedRequests | Source addresses in the nginx log. If a token leaked, replace it (below). |
| HighErrorRate | `docker compose ps` and `docker compose logs api db`. Check the database first. |
| TargetDown | `docker compose ps`, then the logs of the container that is down. |
| DiskAlmostFull | `docker system df`, then `docker image prune -a` to remove images of old versions. |

Commands on the VM run in `/opt/pdm` with `sudo`.

## Roll back a bad version

Deploy the previous commit hash. The database is not changed.

```bash
(cd ansible && ansible-playbook deploy.yml -e target=dev -e image_tag=<previous-commit-hash>)
```

## Replace a leaked token

1. Run `./scripts/new_token.sh <name> <writer|reader>`.
2. Put the printed line into the vault: `(cd ansible && ansible-vault edit host_vars/dev/vault.yml)`.
3. Deploy again. The old token stops working when the API container is replaced.

## Backup

```bash
./scripts/backup.sh dev
```

Saves the readings to `backups/` and to the `backups` container in the state storage account, which exists outside the environments and survives their destruction. The backup is started by hand, so everything written after the last one can be lost.

## Rebuild an environment after losing it

1. Create the VM: `terraform -chdir=infra/envs/dev apply`
2. Set its new address: `export PDM_DEV_IP=$(terraform -chdir=infra/envs/dev output -raw public_ip)`
3. Confirm the host key of the new VM: `ssh pdmadmin@$PDM_DEV_IP hostname`. Without this Ansible stops with "Host key verification failed".
4. Install Docker and deploy the last working version:

   ```bash
   (cd ansible && ansible-playbook playbook.yml deploy.yml -e target=dev -e image_tag=<commit-hash>)
   ```

5. Restore the newest backup: `./scripts/restore.sh dev`

The restore refuses to run if the table already contains readings, so it cannot create duplicates or mix data.
