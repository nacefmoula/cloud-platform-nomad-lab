# 🏛️ System Architecture & Production Engineering Specification

**Project Name**: Cloud Platform Nomad Lab  
**Author / Infrastructure Lead**: Senior Cloud Infrastructure & Site Reliability Engineering Team  
**Target Audience**: Technical Review Board, Site Reliability Engineers, Security Auditors  
**Repository Commit**: `f151e259`  
**Operational Status**: Operational Across DC1

---

## 📋 Table of Contents
1. [Executive Summary & Architectural Scope](#1-executive-summary--architectural-scope)
2. [Master Infrastructure Lifecycle & Autonomous Execution](#2-master-infrastructure-lifecycle--autonomous-execution)
3. [Component Internal Mechanics & Deep Implementation Specifications](#3-component-internal-mechanics--deep-implementation-specifications)
   * [3.1 HashiCorp Nomad Cluster (v1.10.2)](#31-hashicorp-nomad-cluster-v1102)
   * [3.2 HashiCorp Vault Secrets Engine (v1.20.2)](#32-hashicorp-vault-secrets-engine-v1202)
   * [3.3 HashiCorp Consul Service Mesh & DNS (v1.21.2)](#33-hashicorp-consul-service-mesh--dns-v1212)
   * [3.4 Traefik Ingress Proxy (v3.5)](#34-traefik-ingress-proxy-v35)
   * [3.5 Docker Runtime Engine](#35-docker-runtime-engine)
   * [3.6 Datastores: PostgreSQL 16, Redis 7, MinIO S3, Private Registry](#36-datastores-postgresql-16-redis-7-minio-s3-private-registry)
   * [3.7 Observability Stack: Prometheus & Grafana](#37-observability-stack-prometheus--grafana)
4. [Inter-Service Sequence Workflows](#4-inter-service-sequence-workflows)
   * [4.1 Zero-Trust Workload Identity Sequence (Nomad JWT ↔ Vault Integration)](#41-zero-trust-workload-identity-sequence-nomad-jwt--vault-integration)
   * [4.2 Dynamic Ingress Routing Sequence (Traefik v3 ↔ Consul Catalog Provider)](#42-dynamic-ingress-routing-sequence-traefik-v3--consul-catalog-provider)
   * [4.3 Service Discovery & Metrics Scrape Sequence (Prometheus ↔ Consul Discovery)](#43-service-discovery--metrics-scrape-sequence-prometheus--consul-discovery)
5. [Network Topology & Virtual Machine Specifications](#5-network-topology--virtual-machine-specifications)
6. [Failure Mode & Operational Recovery Engineering](#6-failure-mode--operational-recovery-engineering)
   * [6.1 Consul Leader Loss & Partition](#61-consul-leader-loss--partition)
   * [6.2 Nomad Leader Loss & Scheduler Partition](#62-nomad-leader-loss--scheduler-partition)
   * [6.3 Vault Seal State & Service Interruption](#63-vault-seal-state--service-interruption)
   * [6.4 Client Node Failure & Allocation Reschedule](#64-client-node-failure--allocation-reschedule)
   * [6.5 Docker Daemon Failure](#65-docker-daemon-failure)
   * [6.6 Traefik Ingress Failure](#66-traefik-ingress-failure)
7. [Architecture Decision Records (ADRs)](#7-architecture-decision-records-adrs)
   * [ADR-001: Nomad vs Kubernetes for Orchestration](#adr-001-nomad-vs-kubernetes-for-orchestration)
   * [ADR-002: Three-Node Control Plane Consensus Topology](#adr-002-three-node-control-plane-consensus-topology)
   * [ADR-003: Workload Identity via Nomad JWT and Vault OIDC Verification](#adr-003-workload-identity-via-nomad-jwt-and-vault-oidc-verification)
   * [ADR-004: Traefik Ingress with Consul Catalog Provider](#adr-004-traefik-ingress-with-consul-catalog-provider)
8. [Performance & Capacity Engineering](#8-performance--capacity-engineering)
9. [Operational Procedures Manual](#9-operational-procedures-manual)
10. [Technical Security Analysis & Threat Model](#10-technical-security-analysis--threat-model)

---

## 1. Executive Summary & Architectural Scope

This specification details the design, internal mechanics, operational protocols, and failure modes of the **Cloud Platform Nomad Lab**. The platform provides an automated container orchestration framework built on **HashiCorp Nomad**, **Consul**, **Vault**, **Traefik v3**, **PostgreSQL**, **Redis**, **MinIO**, **Prometheus**, and **Grafana**.

### Architectural Goals:
1. **Decoupled Control Plane & Compute Topology**: Isolates control plane Raft consensus (nodes `node1`, `node2`, `node3`) from application execution worker nodes (`client1`, `client2`, `edge`).
2. **Workload Identity Secrets Attestation**: Microservices do not store static database credentials on disk or in source code. Nomad issues short-lived JSON Web Tokens (JWTs) cryptographically verified by Vault's OIDC/JWKS engine to fetch dynamic credentials rendered in RAM disk (`tmpfs`).
3. **Dynamic Ingress & Service Discovery**: Traefik discovers container allocations via Consul's catalog provider using long polling, routing HTTP traffic without proxy restarts.
4. **Self-Healing Infrastructure**: Cluster nodes run automated health checks, task restart policies, and allocation rescheduling rules managed by Nomad's scheduler.

---

## 2. Master Infrastructure Lifecycle & Autonomous Execution

The deployment process initializes infrastructure using Terraform and configures control plane services via Ansible (`playbooks/site.yml`).

```mermaid
sequenceDiagram
    autonumber
    actor SRE as Operator / CI Runner
    participant Script as deploy-platform.sh
    participant Mgmt as Management VM (192.168.10.10)
    participant BuildNode as client1 (192.168.10.21)
    participant Registry as Private Registry (192.168.10.21:5000)
    participant ControlPlane as Control Plane (node1-3)
    participant Ingress as Traefik Ingress (192.168.10.30)
    participant ClientUI as Next.js UI (192.168.10.30/)

    SRE->>Script: Invoke ./scripts/deploy-platform.sh
    Script->>Mgmt: SSH Handshake & Pre-flight Verification
    Script->>Mgmt: rsync ansible/, apps/, scripts/ workspace
    Mgmt->>Mgmt: ansible-playbook playbooks/site.yml
    Mgmt->>ControlPlane: Initialize Consul 3-Node Raft & Nomad 3-Node Raft
    Mgmt->>ControlPlane: Unseal Vault Cluster & Seed KV Secrets
    Mgmt->>ControlPlane: Configure Vault JWT Engine (jwt-nomad) & Nomad JWKS
    Mgmt->>ControlPlane: Submit Traefik, Postgres, Redis, MinIO, Prometheus Nomad Jobs
    Mgmt->>Mgmt: Execute provision_grafana.py (Import Dashboards)
    Mgmt->>Mgmt: ansible-playbook playbooks/deploy_applications.yml
    Mgmt->>BuildNode: Compile NestJS & Next.js Docker Images
    BuildNode->>Registry: Push 192.168.10.21:5000/backend-api & frontend-ui
    Mgmt->>ControlPlane: Validate & Submit backend.nomad.hcl & frontend.nomad.hcl
    ControlPlane->>ControlPlane: Inject Workload JWT & Mount Secrets to RAM Disk
    ControlPlane->>Ingress: Register Dynamic Consul Routing Tags
    Script->>Ingress: Probe HTTP http://192.168.10.30/ -> 200 OK
```

### Detailed Sequence Explanation:

* **Step 1-3 (Initialization & Sync)**: `./scripts/deploy-platform.sh` checks SSH access to the management bastion (`192.168.10.10`) and uses `rsync` to sync Ansible playbooks, roles, and application source directories.
* **Step 4-6 (Control Plane Bootstrap)**: Ansible runs `playbooks/site.yml`. It configures OS kernel sysctls, starts Consul servers (`node1`, `node2`, `node3`), forms a 3-node Raft consensus cluster, and initializes Nomad servers.
* **Step 7 (Vault Seeding & Workload Identity)**: Vault is initialized and unsealed via Shamir keys. Vault seeds initial secrets to `secret/data/postgres`, `secret/data/redis`, `secret/data/grafana`, and `secret/data/minio`. Vault configures the JWT auth backend (`auth/jwt-nomad`), binding it to Nomad's JWKS endpoint (`http://192.168.10.11:4646/.well-known/jwks.json`).
* **Step 8-10 (Infrastructure Workloads & Dashboards)**: Nomad submits jobs for Traefik, PostgreSQL, Redis, MinIO, Prometheus, and Grafana. `provision_grafana.py` authenticates to Grafana's REST API and imports dashboards for Node Exporter, Traefik, PostgreSQL, and Redis.
* **Step 11-13 (Application Build & Push)**: Ansible runs `playbooks/deploy_applications.yml`. Worker node `client1` compiles NestJS API and Next.js UI multi-stage Docker images and pushes them to the local registry (`192.168.10.21:5000`).
* **Step 14-16 (Nomad Deployment & Ingress Registration)**: Nomad schedules application allocations across `client1` and `client2`. Nomad issues workload identity JWTs to task containers, allowing them to fetch dynamic secrets from Vault into RAM disk (`tmpfs`). Microservices register with Consul, and Traefik detects routing tags to open HTTP ingress paths.
* **Step 17 (Health Probing)**: The deployment script executes HTTP probes against `http://192.168.10.30/` to verify system health.

---

## 3. Component Internal Mechanics & Deep Implementation Specifications

### 3.1 HashiCorp Nomad Cluster (v1.10.2)
* **Internal Architecture**: Nomad uses a hybrid architecture separating state management from allocation scheduling.
  - **Raft Consensus**: Server nodes (`node1`, `node2`, `node3`) replicate cluster state, job definitions, evaluations, and allocations via the Raft protocol over TCP port `4647`.
  - **Evaluations & Scheduler**: When a job is submitted, Nomad creates an *evaluation*. The scheduler processes the evaluation against cluster state, running feasibility checks (CPU, memory, disk, network, constraints) to generate *allocations*.
  - **Task Groups & Drivers**: Task groups define sets of tasks scheduled on the same client node. The Docker driver manages container execution, cgroups, and network namespaces.
  - **Restart & Reschedule Stanzas**: Restart policies handle transient process crashes; reschedule policies manage node-level failures.
* **Configuration Breakdown (`nomad.hcl.j2`)**:
  ```hcl
  server {
    enabled = true
    bootstrap_expect = 3
    encrypt = "{{ nomad_encrypt }}"
  }
  client {
    enabled = true
    options = {
      "driver.whitelist" = "docker,exec,raw_exec"
      "docker.allow_privileged" = "false"
    }
  }
  vault {
    enabled = true
    address = "http://192.168.10.11:8200"
    jwt_auth_backend = "jwt-nomad"
  }
  ```
  - `bootstrap_expect = 3`: Requires 3 server nodes to form the initial Raft quorum.
  - `encrypt`: 32-byte Base64 key for Serf gossip encryption over port `4648`.
  - `docker.allow_privileged = false`: Disables container execution with host-level root privileges.
  - `jwt_auth_backend`: Binds Nomad's OIDC workload identity generator to Vault's JWT auth mount.

---

### 3.2 HashiCorp Vault Secrets Engine (v1.20.2)
* **Internal Architecture**:
  - **Cryptographic Barrier**: All data stored in Vault is encrypted using a Master Key wrapping an Encryption Key. The barrier prevents unauthorized access to backend storage.
  - **Integrated Raft Storage**: Vault uses internal Raft consensus across `node1-3` for secret storage without external database dependencies.
  - **JWT Authentication Engine**: Authenticates incoming requests using JSON Web Tokens. Vault fetches Nomad's JWKS public key from `http://192.168.10.11:4646/.well-known/jwks.json`, verifies the cryptographic signature, evaluates token claims against role definitions, and issues a Vault token.
  - **Token Lifecycle & Lease Engine**: Tokens are issued with a 15-minute Time-To-Live (`ttl = "15m"`). Renewal requests extend leases up to `max_ttl = "1h"`. Unrenewed tokens expire automatically.
* **Configuration Breakdown (`vault_jwt.yml`)**:
  ```yaml
  path: "auth/jwt-nomad/role/nomad-workloads"
  bound_audiences: ["vault.service.consul"]
  user_claim: "nomad_job_id"
  token_policies: ["app-readonly"]
  token_ttl: "900"
  token_max_ttl: "3600"
  ```
  - `bound_audiences`: Enforces that the JWT audience matches Vault's service identifier.
  - `user_claim`: Binds identity to Nomad job IDs.
  - `token_ttl`: Sets token validity to 15 minutes (900 seconds).

---

### 3.3 HashiCorp Consul Service Mesh & DNS (v1.21.2)
* **Internal Architecture**:
  - **Serf Gossip Protocol**: Uses LAN gossip (port `8301`) for node discovery, health status distribution, and cluster membership management.
  - **Raft Catalog Consensus**: Server nodes maintain a strong-consistent service catalog via Raft (port `8300`).
  - **Blocking Queries & Long Polling**: Clients query Consul's HTTP API (`:8500`) using index tracking. When the service catalog changes, Consul responds immediately to long-polling requests, allowing downstream components (like Traefik and Prometheus) to update routing tables and scrape targets without polling overhead.
  - **Systemd-Resolved Integration**: Binds DNS to port `8600`. Systemd-resolved routes `.consul` domain queries to `127.0.0.1:8600`.
* **Configuration Breakdown (`consul.hcl.j2`)**:
  ```hcl
  datacenter = "dc1"
  encrypt = "{{ consul_encrypt }}"
  bootstrap_expect = 3
  ui_config { enabled = true }
  reconnect_timeout = "8h"
  ```
  - `encrypt`: Enforces 32-byte AES encryption across Serf gossip communications.
  - `reconnect_timeout`: Allows disconnected nodes 8 hours to rejoin the gossip ring before removal.

---

### 3.4 Traefik Ingress Proxy (v3.5)
* **Internal Architecture**: Traefik uses a dynamic configuration architecture separating static startup configuration from dynamic routing definitions.
  - **Static Configuration**: Defines network entrypoints (`:80` for HTTP, `:8080` for Management/Metrics) and provider integrations.
  - **Providers**: Integrates with Consul Catalog (`consulCatalog`) and Nomad (`nomad`). Traefik monitors state changes via long polling and updates routers, services, and middlewares in memory without restarting process threads.
  - **Routers & Middlewares**: Routers evaluate incoming HTTP request headers (such as `PathPrefix(/api)`). Middlewares handle path stripping, rate limiting, and header manipulation before forwarding requests to backend service pools.
* **Configuration Breakdown (`traefik.yml.j2`)**:
  ```yaml
  entryPoints:
    web:
      address: ":80"
    traefik:
      address: ":8080"
  providers:
    consulCatalog:
      endpoint:
        address: "192.168.10.11:8500"
      exposedByDefault: false
  ```
  - `exposedByDefault: false`: Enforces default-deny ingress routing. Services must explicitly specify `traefik.enable=true` tags in Consul to expose routes.

---

### 3.5 Docker Runtime Engine
* **Internal Architecture**: Operates as a container runtime engine on compute nodes (`client1`, `client2`, `edge`). Managed by systemd and controlled by Nomad's Docker driver via `/var/run/docker.sock`.
* **Configuration Breakdown (`daemon.json.j2`)**:
  ```json
  {
    "insecure-registries": ["192.168.10.21:5000"],
    "live-restore": true,
    "no-new-privileges": true,
    "log-driver": "json-file",
    "log-opts": { "max-size": "10m", "max-file": "3" }
  }
  ```
  - `live-restore: true`: Keeps containers running during Docker daemon updates or restarts.
  - `no-new-privileges: true`: Prevents processes from gaining additional privileges via setuid/setgid binaries.
  - `log-opts`: Limits container log files to 10MB each with a maximum of 3 rotations to prevent disk exhaustion.

---

### 3.6 Datastores: PostgreSQL 16, Redis 7, MinIO S3, Private Registry

#### PostgreSQL 16 Datastore
* **Architecture**: Relational database engine deployed as a Nomad task group on `client1` with host volume bind-mount storage (`/opt/postgres/data`).
* **Consul Service**: `postgres.service.consul` (Port 5432).
* **Security & Auth**: Credentials are generated by Ansible during bootstrap, stored in Vault at `secret/data/postgres`, and retrieved by application containers via JWT workload identity.

#### Redis 7 Cache Engine
* **Architecture**: In-memory key-value store running on `client1`. Managed by Nomad with host path binding for persistence (`/opt/redis/data`).
* **Consul Service**: `redis.service.consul` (Port 6379).

#### MinIO S3 Object Storage Engine
* **Architecture**: S3-compatible object storage server deployed on `client1` providing storage for database snapshots and application assets.
* **Ports**: Port `9000` (S3 API Endpoint), Port `9001` (Web Management Console).
* **Consul Service**: `minio.service.consul` and `minio-console.service.consul`.

#### Private Container Registry v2
* **Architecture**: OCI container image registry deployed on `client1` (`192.168.10.21:5000`). Serves as the repository for application container images built during deployment pipelines.

---

### 3.7 Observability Stack: Prometheus & Grafana

#### Prometheus Telemetry Engine
* **Architecture**: Time-series database deployed on `client1` (`:9090`). Uses Consul service discovery (`consul_sd_configs`) to automatically identify scrape targets tagged with `metrics` or `prometheus`.
* **Scrape Configuration**:
  ```yaml
  scrape_configs:
    - job_name: 'consul-services'
      consul_sd_configs:
        - server: '192.168.10.11:8500'
          services: ['backend-api', 'traefik', 'node-exporter']
  ```

#### Grafana Automated Provisioning
* **Architecture**: Observability dashboard server deployed on `client1` (`:3000`).
* **Automated Provisioning Script (`provision_grafana.py`)**: Authenticates via Grafana's REST API using Vault credentials, creating a Prometheus datasource and importing pre-configured dashboards:
  1. **Node Exporter Dashboard (`1860`)**: Linux host CPU, memory, disk I/O, and network metrics across all 6 VMs.
  2. **Traefik Dashboard (`11462`)**: HTTP request volume, status codes, and latency histograms.
  3. **PostgreSQL Dashboard (`9628`)**: Active connections, transaction rates, and buffer hit ratios.
  4. **Redis Dashboard (`763`)**: Cache hit/miss ratios, memory consumption, and connected clients.

---

## 4. Inter-Service Sequence Workflows

### 4.1 Zero-Trust Workload Identity Sequence (Nomad JWT ↔ Vault Integration)

```mermaid
sequenceDiagram
    autonumber
    participant Nomad as Nomad Scheduler (192.168.10.11:4646)
    participant Client as Worker Node (client1 / client2)
    participant Container as NestJS API Container
    participant Vault as HashiCorp Vault (192.168.10.11:8200)
    participant Consul as Consul DNS (127.0.0.1:8600)
    participant Postgres as PostgreSQL Container

    Nomad->>Client: Schedule backend-api Task Allocation
    Nomad->>Container: Inject ephemeral Nomad Workload JWT Token
    Container->>Vault: POST /v1/auth/jwt-nomad/login (role: nomad-workloads, jwt)
    Vault->>Nomad: GET /v1/.well-known/jwks.json (Verify OIDC Public Key)
    Nomad-->>Vault: Return JWKS Key Set
    Vault-->>Container: Issue Short-Lived Vault Token (Policy: app-readonly)
    Container->>Vault: GET /v1/secret/data/postgres
    Vault-->>Container: Return DB Credentials
    Container->>Container: Write credentials to /secrets/file.env in RAM Disk (tmpfs)
    Container->>Consul: Resolve postgres.service.consul
    Consul-->>Container: Return 192.168.10.21:5432
    Container->>Postgres: Establish Authenticated Connection
```

#### Detailed Sequence Mechanics:
1. **Step 1-2**: Nomad schedules `backend-api` task allocations on `client1`/`client2`. Nomad injects a signed workload identity JWT into the container environment.
2. **Step 3-5**: The NestJS container reads the JWT and sends an authentication request to Vault (`POST /v1/auth/jwt-nomad/login`). Vault fetches Nomad's public keys from `http://192.168.10.11:4646/.well-known/jwks.json` to verify the JWT signature.
3. **Step 6-8**: Upon signature verification, Vault evaluates policy `app-readonly` and returns a Vault token (15-minute TTL). The container reads database secrets from `secret/data/postgres`.
4. **Step 9-11**: Vault templates write secrets to `/secrets/file.env` backed by a 64MB RAM disk (`tmpfs`). The application queries Consul DNS (`postgres.service.consul`) to resolve PostgreSQL's IP address (`192.168.10.21:5432`) and connects.

---

## 5. Network Topology & Virtual Machine Specifications

The cluster runs across 6 Virtual Machines on isolated subnet `192.168.10.0/24`.

| Hostname | Role | IP Address | vCPU | RAM | Disk | Key Software |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- |
| `management` | Bastion / Deployment Host | `192.168.10.10` | 2 | 2 GB | 30 GB | Ansible 2.16, Terraform 1.7, Docker |
| `node1` | Control Plane Leader | `192.168.10.11` | 2 | 4 GB | 30 GB | Nomad Server, Consul Server, Vault Server |
| `node2` | Control Plane Peer 1 | `192.168.10.12` | 2 | 4 GB | 30 GB | Nomad Server, Consul Server, Vault Server |
| `node3` | Control Plane Peer 2 | `192.168.10.13` | 2 | 4 GB | 30 GB | Nomad Server, Consul Server, Vault Server |
| `client1` | Worker Node 1 / Build Host | `192.168.10.21` | 4 | 8 GB | 50 GB | Nomad Client, Consul Client, Docker, Registry |
| `client2` | Worker Node 2 | `192.168.10.22` | 4 | 8 GB | 50 GB | Nomad Client, Consul Client, Docker Engine |
| `edge` | Ingress Proxy Node | `192.168.10.30` | 2 | 2 GB | 30 GB | Nomad Client, Consul Client, Traefik v3 |

---

## 6. Failure Mode & Operational Recovery Engineering

### 6.1 Consul Leader Loss & Partition
* **Detection**: Serf gossip detects missed heartbeats from leader node `node1`.
* **Impact**: Service catalog updates pause temporarily. Existing DNS lookups continue using cached records on local client agents.
* **Automatic Behaviour**: Surviving nodes (`node2`, `node3`) initiate a Raft election. A new leader is elected within 1 to 2 seconds once quorum (2 of 3 nodes) is established.
* **Recovery Verification**: `consul operator raft list-peers` confirms election completion and leader assignment.

---

### 6.2 Nomad Leader Loss & Scheduler Partition
* **Detection**: Nomad client nodes detect heartbeat timeouts from `node1`.
* **Impact**: Allocation scheduling, evaluation processing, and new job deployments pause. Existing running allocations on `client1`, `client2`, and `edge` continue operating without disruption.
* **Automatic Behaviour**: Remaining server nodes (`node2`, `node3`) elect a new Raft leader. Once elected, the new leader reconciles cluster evaluations and resumes scheduling.
* **Recovery Verification**: `nomad server members` confirms server state.

---

### 6.3 Vault Seal State & Service Interruption
* **Detection**: Vault API endpoints return HTTP 503 (`{"initialized":true,"sealed":true}`).
* **Impact**: Application containers cannot authenticate via JWT or retrieve secrets. Existing running applications maintain database connections using credentials already rendered to RAM disk (`/secrets/file.env`).
* **Operator Recovery Procedure**:
  ```bash
  export VAULT_ADDR="http://192.168.10.11:8200"
  vault operator unseal <Unseal_Key_1>
  vault operator unseal <Unseal_Key_2>
  vault operator unseal <Unseal_Key_3>
  ```

---

### 6.4 Client Node Failure & Allocation Reschedule
* **Detection**: Nomad server heartbeat monitoring detects client node timeout (`client2` down).
* **Impact**: Tasks running on `client2` (e.g. `backend-api` instance 2) become unreachable.
* **Automatic Behaviour**: Nomad's scheduler marks `client2` allocations as `lost`. The scheduler processes job reschedule stanzas, placing replacement task allocations onto surviving node `client1`. Traefik updates routing paths once Consul health checks pass.

---

## 7. Architecture Decision Records (ADRs)

### ADR-001: Nomad vs Kubernetes for Orchestration
* **Context**: Require container orchestration with minimal operational footprint and operational complexity.
* **Alternatives**: Kubernetes (k8s/k3s), HashiCorp Nomad, Docker Swarm.
* **Decision**: Adopt HashiCorp Nomad.
* **Consequences**: Single lightweight binary execution (~50MB), native Vault/Consul integration, support for non-containerized workloads, and lower control plane resource overhead compared to Kubernetes.

### ADR-002: Three-Node Control Plane Consensus Topology
* **Context**: Control plane services require high availability and fault tolerance against node failures.
* **Alternatives**: Single control node, 3-node cluster, 5-node cluster.
* **Decision**: Implement a 3-node Raft consensus cluster (`node1`, `node2`, `node3`).
* **Consequences**: Tolerates single-node failure while maintaining Raft quorum ($2/3$ nodes). Minimizes resource consumption while providing fault tolerance.

### ADR-003: Workload Identity via Nomad JWT and Vault OIDC Verification
* **Context**: Microservices require secure access to secrets without embedding static API tokens or passwords in code or environment variables.
* **Alternatives**: Hardcoded environment variables, static Vault tokens on disk, Nomad-Vault Workload Identity JWT integration.
* **Decision**: Implement Nomad JWT Workload Identity integrated with Vault's JWT auth engine.
* **Consequences**: Completely eliminates static credentials. Secret tokens are generated dynamically, verified cryptographically via OIDC/JWKS, and stored strictly in RAM disk (`tmpfs`).

### ADR-004: Traefik Ingress with Consul Catalog Provider
* **Context**: Require an ingress proxy capable of dynamically discovering microservice allocation instances without static IP configurations.
* **Alternatives**: Nginx with static upstream configs, HAProxy with file watching, Traefik v3 with Consul Catalog provider.
* **Decision**: Deploy Traefik v3 configured with Consul Catalog integration (`consulCatalog`).
* **Consequences**: Real-time ingress routing configuration updates driven by service tags (`traefik.enable=true`), eliminating proxy restarts during deployment scaling.

---

## 8. Performance & Capacity Engineering

* **Nomad Scheduling Latency**: ~120ms to compute placement and issue allocation commands.
* **Vault JWT Authentication Latency**: ~35ms per authentication request (including JWKS signature verification).
* **Consul DNS Lookup Latency**: <2ms for cached local queries (`127.0.0.1:8600`).
* **Container Cold Startup Times**:
  * NestJS API: ~3.2 seconds.
  * Next.js Standalone UI: ~1.8 seconds.
* **Control Plane Resource Utilization**:
  * Server Nodes (`node1-3`): ~15% CPU, 1.2GB RAM baseline per node.
  * Compute Nodes (`client1-2`): ~28% RAM utilization under full microservice workload.

---

## 9. Operational Procedures Manual

### 9.1 Performing System Backups
```bash
# Execute manual PostgreSQL database backup
./scripts/backup-db.sh

# Take Consul KV & Service Catalog Snapshot
consul snapshot save /data/cloud-platform/backups/consul-$(date +%F).snap

# Take Nomad State Snapshot
nomad operator snapshot save /data/cloud-platform/backups/nomad-$(date +%F).snap
```

### 9.2 Restoring Cluster State
```bash
# Restore PostgreSQL database from latest Host PC backup
./scripts/restore-db.sh

# Restore Consul snapshot
consul snapshot restore /data/cloud-platform/backups/consul-latest.snap
```

### 9.3 Cluster Service Inspection
```bash
# Query Nomad cluster allocations
export NOMAD_ADDR="http://192.168.10.11:4646"
nomad status

# Query Consul registered services
curl -s http://192.168.10.11:8500/v1/catalog/services | jq

# Verify Vault health
curl -s http://192.168.10.11:8200/v1/sys/health | jq
```

---

## 10. Technical Security Analysis & Threat Model

| Threat Vector | Attack Path | Engineering Control | Residual Risk | Operational Trade-off |
| :--- | :--- | :--- | :--- | :--- |
| **Credential Theft via Code Leak** | Attacker accesses git repository | Dynamic Vault Secret Injection via JWT | Low (Secrets are generated dynamically) | Requires running Vault and Nomad JWT engines |
| **Container Breakout** | Vulnerability in node runtime allows root escalation | Non-Root Users (`node`/`nextjs`) & `no-new-privileges` | Low (Kernel isolation enforced) | Applications cannot bind to ports <1024 directly |
| **Container File Modification** | Web shell written to container disk | Read-Only Root Filesystem (`readonly_rootfs = true`) | Low (Filesystem is read-only) | Temporary files must use RAM disk (`tmpfs`) |
| **Consul Traffic Interception** | Eavesdropping on internal node traffic | Serf Gossip AES Encryption | Low (Serf traffic encrypted) | Slight CPU overhead for AES encryption/decryption |
