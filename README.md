# predictive-maintenance-platform

A small industrial telemetry platform used to practise DevOps and security: containerised services, least-privilege access, infrastructure as code (Terraform, Ansible), CI/CD pipelines and monitoring across three environments (dev, stage, prod). Machine data is simulated using the AI4I 2020 Predictive Maintenance dataset.

## Status

Portfolio and learning project, built with the help of an AI assistant. The Azure environments are created for a work session and destroyed afterwards, so there is no permanent live demo.

| Area | Tools |
|---|---|
| Application | FastAPI, PostgreSQL, nginx, Docker Compose |
| Infrastructure | Terraform on Azure, one module and three environments with separate state |
| Configuration and deployment | Ansible, Ansible Vault |
| CI | GitHub Actions: tests, linting, Terraform validation, alert rule tests, Trivy scan, image in GHCR |
| Delivery | Jenkins: dev, stage, manual approval, prod |
| Monitoring | Prometheus with alert rules, Grafana |
| Disaster recovery | Backups in Azure Blob Storage, [runbook](docs/runbook.md) |

## Architecture

The application runs as three Docker containers, each with a single responsibility:

- **nginx**: the only entry point from the outside. Terminates HTTPS and forwards requests to the API.
- **API** (FastAPI): application logic and access control. Authenticates clients with bearer tokens, checks their role and validates incoming data.
- **PostgreSQL**: stores machine readings. Not reachable from outside the stack.

They are split across two Docker networks:

- **frontend**: nginx and the API
- **backend**: the API and PostgreSQL

A third network, **monitoring**, connects Prometheus and Grafana with the API. Both listen only on localhost.

nginx is the only service exposed to the internet, so it has no network path to the database. If nginx is compromised, the attacker still cannot reach PostgreSQL directly.

```
   internet (8443 HTTPS, 8080 redirects to HTTPS)
                    │
       ┌──────── frontend ────────┐
       │   nginx  ◄──►  api       │
       └──────────────────────────┘
                   api  ◄──►  db
               └────── backend ──────┘
```

### From commit to production

```
commit ──► GitHub Actions ──► image in GHCR, tagged with the commit hash
           tests, scan               │
                                     ▼
           Jenkins:  dev ──► stage ──► manual approval ──► prod
```

The image is built once. Prod runs the same image that was tested on stage. Rolling back means deploying an older commit hash.

### Access control

- Machines and people use separate bearer tokens. Each token has one role: `writer` (can only submit readings) or `reader` (can only read them).
- The API stores only SHA-256 hashes of tokens, never the tokens themselves.
- The API connects to PostgreSQL with two dedicated accounts: `pdm_writer` (INSERT only) and `pdm_reader` (SELECT only). Neither can modify or drop tables. The admin account is used only for database initialisation.

## How to run locally

Requirements: Docker with the Compose plugin, OpenSSL, Git.

1. Clone the repository:

   ```bash
   git clone https://github.com/szymnli/predictive-maintenance-platform.git
   cd predictive-maintenance-platform
   ```

2. Create `.env` and generate database passwords:

   ```bash
   cp .env.example .env
   for v in POSTGRES_PASSWORD PDM_WRITER_PASSWORD PDM_READER_PASSWORD; do
     sed -i "s|^$v=.*|$v=$(openssl rand -hex 24)|" .env
   done
   ```

3. Generate API tokens. Each command saves the token to `secrets/<name>.token` and prints a `name:role:hash` line:

   ```bash
   ./scripts/new_token.sh replayer writer
   ./scripts/new_token.sh analyst reader
   ```

   Put both printed lines into `.env`, separated by a comma:

   ```
   API_TOKENS=replayer:writer:<hash>,analyst:reader:<hash>
   ```

4. Check that no variable in `.env` is empty (expected output: `0`):

   ```bash
   grep -c '=$' .env
   ```

5. Generate a self-signed TLS certificate for nginx:

   ```bash
   mkdir -p nginx/certs
   openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
     -keyout nginx/certs/server.key -out nginx/certs/server.crt \
     -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost"
   chmod 600 nginx/certs/server.key
   ```

6. Start the stack:

   ```bash
   docker compose up -d --build
   ```

7. Verify it works (expected output: `{"status":"healthy"}`):

   ```bash
   curl --cacert nginx/certs/server.crt https://localhost:8443/health
   ```

## Machine simulator

`scripts/replay.py` downloads the dataset and sends it to the API row by row, like a line of machines would:

```bash
python3 scripts/replay.py --count 500 --interval 0.5
```

`--broken-sensor 0.2` makes 20% of the readings impossible. The API rejects them and an alert fires after about two minutes.

## Monitoring

![Grafana dashboard during a simulated sensor failure](docs/grafana.png)

| Address | What it shows |
|---|---|
| http://localhost:3000 | Grafana dashboard |
| http://localhost:9090/alerts | Prometheus alerts |

On a VM both listen only on its localhost, so open an SSH tunnel first:

```bash
ssh -L 3000:localhost:3000 -L 9090:localhost:9090 pdmadmin@<vm-ip>
```

Alerts cover: no new readings, many rejected readings, a rising share of machine failures, many denied requests, server errors, a monitoring target that is down and a full disk. The rules most specific to this application have unit tests in `monitoring/prometheus/alerts_test.yml`, which run in CI. Alerts are shown in Prometheus and Grafana; sending them by email or chat is not configured.

## Deploying to Azure

Requirements: Azure CLI (logged in), Terraform, Ansible, an SSH key pair with the public key in `infra/ssh_keys/laptop.pub`, and the vault password in `~/.config/pdm/vault_pass`. The state storage account is created once with `scripts/bootstrap-tfstate.sh`.

1. Create the virtual machine. SSH is allowed only from your own address, so it is passed as a variable:

   ```bash
   export TF_VAR_admin_ip_cidr="$(curl -4s https://ifconfig.me)/32"
   terraform -chdir=infra/envs/dev init
   terraform -chdir=infra/envs/dev apply
   ```

2. Install Docker and deploy an image built by CI:

   ```bash
   cd ansible
   ansible-galaxy collection install -r requirements.yml
   export PDM_DEV_IP=$(terraform -chdir=../infra/envs/dev output -raw public_ip)
   ansible-playbook playbook.yml deploy.yml -e target=dev -e image_tag=$(git rev-parse origin/main)
   cd ..
   ```

3. Destroy the environment after the session:

   ```bash
   terraform -chdir=infra/envs/dev destroy
   ```

`stage` and `prod` work the same way.

## Jenkins

Jenkins runs locally in Docker and is configured entirely from `jenkins/jenkins.yaml`. It uses the SSH key and the vault password from the host.

```bash
mkdir -p secrets
(umask 077; openssl rand -hex 16 > secrets/jenkins_admin.password)
docker compose -f jenkins/compose.yaml up -d --build
```

If your key is not `~/.ssh/id_ed25519`, set `SSH_KEY_FILE` to its path. The key must not have a passphrase. Jenkins runs as user 1000 in the container, so on Linux your user id must also be 1000 (check with `id -u`).

Open http://localhost:8081, log in as `admin` and start the `deploy` job with the commit hash and the three VM addresses. The pipeline stops before prod and waits for approval.

## Dataset

AI4I 2020 Predictive Maintenance Dataset [Dataset]. (2020). UCI Machine Learning Repository. https://doi.org/10.24432/C5HS5C

Licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The dataset is downloaded at runtime and is not stored in this repository.
