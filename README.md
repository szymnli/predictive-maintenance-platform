# predictive-maintenance-platform

A small industrial telemetry platform used to practise DevOps and security: containerised services, least-privilege access, infrastructure as code (Terraform, Ansible), CI/CD pipelines and monitoring across three environments (dev, stage, prod). Machine data is simulated using the [AI4I 2020 Predictive Maintenance dataset](https://archive.ics.uci.edu/dataset/601/ai4i+2020+predictive+maintenance+dataset).

## Status

Work in progress. The local stack (nginx, API, PostgreSQL) is done. Azure infrastructure with Terraform is next.

## Architecture

The stack runs as three Docker containers, each with a single responsibility:

- **nginx**: the only entry point from the outside. Terminates HTTPS and forwards requests to the API.
- **API** (FastAPI): application logic and access control. Authenticates clients with bearer tokens, checks their role and validates incoming data.
- **PostgreSQL**: stores machine readings. Not reachable from outside the stack.

The containers are split across two Docker networks:

- **frontend**: nginx and the API
- **backend**: the API and PostgreSQL

nginx is the only service exposed to the internet, so it has no network path to the database. If nginx is compromised, the attacker still cannot reach PostgreSQL directly.

```
   internet (8443 HTTPS, 8080 redirects to HTTPS)
                    │
       ┌──────── frontend ────────┐
       │   nginx  ◄──►  api       │
       └──────────────────────────┘
                   api  ◄──►  db
               └──────── backend ────────┘
```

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

## Dataset

AI4I 2020 Predictive Maintenance Dataset [Dataset]. (2020). UCI Machine Learning Repository. https://doi.org/10.24432/C5HS5C

Licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The dataset is downloaded at runtime and is not stored in this repository.
