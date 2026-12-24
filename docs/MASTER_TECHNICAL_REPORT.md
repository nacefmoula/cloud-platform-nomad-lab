# 🏛️ Production-Oriented Reference Architecture & SRE Operational Handbook
**Platform Title**: Cloud Platform Nomad Lab  
**Document Type**: Production-Oriented Reference Architecture, SRE Operations Manual, Security Hardening Guide, Disaster Recovery Manual & DevSecOps Handbook  
**Author**: Senior Infrastructure Engineering & Site Reliability Team  
**Repository**: `cloud-platform-nomad-lab`  
**Operational Baseline**: Production-Inspired Laboratory Baseline (`dc1`)  
**Target Audience**: Cloud Architects, SREs, Security Engineers, Infrastructure Engineers, Technical Reviewers  

---

# CHAPTER 1: Platform Vision, Architectural Trade-offs & Baseline Measurements

## 1.1 Why This Technology Stack Was Selected
Modern container orchestration is dominated by Kubernetes (`k8s`/`k3s`). However, for mid-sized organizations, edge deployments, and resource-constrained bare-metal/private-cloud environments, Kubernetes introduces significant operational overhead:
* **Control Plane Overhead**: A minimal high-availability Kubernetes control plane (`etcd`, `kube-apiserver`, `kube-controller-manager`, `kube-scheduler`, `CoreDNS`, and CNI plugins) typically consumes between **3,500 MB and 5,000 MB of RAM** across master nodes under standard operating conditions before application containers are scheduled.
* **Operational Complexity**: Kubernetes relies on dozens of microservices, custom resource definitions (CRDs), complex ingress controllers, and heavy API abstractions.
* **Storage Footprint**: `etcd` requires dedicated high-IOPS storage and strict write latency bounds (<10ms) to reduce the likelihood of Raft quorum instability.

To address these constraints, **Cloud Platform Nomad Lab** was designed as a **production-oriented reference architecture** built around the **HashiCorp Infrastructure Ecosystem** (Nomad, Consul, Vault).

### Architectural Trade-off & Decision Matrix

| Dimension | Kubernetes Ecosystem (K8s + Istio + Vault) | HashiCorp Ecosystem (Nomad + Consul + Vault) | Engineering Justification for Selection |
| :--- | :--- | :--- | :--- |
| **Control Plane Memory** | 3,500 MB – 5,000 MB RAM | **~450 MB RAM** | **~85% reduction** in control plane RAM observed during lab testing; allocates maximum physical memory to application workloads. |
| **Binary Architecture** | Dozens of microservices & CRDs | **Single static Go binary** per core component | Simplifies OS package management, upgrades, and systemd process supervision. |
| **Cluster Bootstrap Time** | 15 – 30 minutes | **< 4 minutes** via `./deploy.sh` | Facilitates rapid deployment and automated disaster recovery bootstrapping under test conditions. |
| **Workload Flexibility** | Containers only (VMs require KubeVirt) | Containers, raw binaries, Java JARs, QEMU VMs | Native multi-driver execution without third-party abstraction CRDs. |
| **Secrets Integration** | Requires External Secrets Operator | **Native Workload Identity (JWKS)** | Direct cryptographic token exchange between Nomad and Vault intended to avoid static credentials on disk. |

---

## 1.2 Quantitative Resource Comparison & Measurement Context

```
Kubernetes Control Plane Memory Footprint (Observed / Estimated Range):
[ etcd: ~800MB ] [ kube-apiserver: ~1200MB ] [ controller-mgr: ~500MB ] [ scheduler: ~300MB ] [ CNI/DNS: ~700MB ] = ~3,500 MB

HashiCorp Nomad Control Plane Memory Footprint (Observed Laboratory RSS Memory Value):
[ Nomad Server: ~120MB ] [ Consul Server: ~180MB ] [ Vault Server: ~150MB ] = ~450 MB (~85% Memory Reduction)
```

> **Measurement Methodology Context**: Figures represent observed laboratory RSS values measured via `ps aux` and `systemd-cgtop` during testing under nominal load. Results should be considered representative of the experimental platform and not universal production benchmarks.

---

## 1.3 Repository Traceability
* Master Infrastructure Playbook: `ansible/playbooks/site.yml`
* Variable Definitions: `ansible/group_vars/all.yml`
* Automated Deployment Trigger: `deploy.sh` / `scripts/deploy-platform.sh`
* Platform Validation Framework: `scripts/validate-platform.sh`

---

## 1.4 Evidence & Screenshots

Screenshot 1.1 – Control Plane Memory Consumption Comparison (Nominal vs Idle State)
* **Purpose**: Demonstrates the reduced memory footprint of Nomad, Consul, and Vault control plane services compared to standard Kubernetes baseline installations.
* **Command Executed**: `ps aux | grep -E "(nomad|consul|vault)" | awk '{print $11, $6/1024 "MB"}'`
* **Expected Result**: Combined RSS memory usage across all three control daemons totals under 500 MB.
* **Interpretation**: Confirms significant control plane resource savings on master nodes under laboratory testing conditions.
* **Evidence Collected**: Measured RSS figures recorded during cluster idle state.


Screenshot 1.2 – Initial Zero-Touch Cluster Bootstrap Output (`./deploy.sh`)
* **Purpose**: Validates the end-to-end execution of the master platform deployment script.
* **Command Executed**: `./deploy.sh`
* **Expected Result**: Execution completes successfully across all 5 phases in under 4 minutes under nominal network conditions.
* **Interpretation**: Verifies automated infrastructure bootstrapping and microservice placement.
* **Evidence Collected**: Terminal execution logs returning zero exit code.


---

# CHAPTER 2: Hardware Capacity Sizing, Memory Budgeting & Subnet Architecture

## 2.1 Virtual Machine Topology Matrix
The lab infrastructure runs across **7 QEMU/KVM virtual machines** provisioned via Libvirt on Ubuntu Server 24.04 LTS:

| Hostname | Role | vCPU | RAM (MB) | Disk (GB) | Primary Subnet IP | Secondary Subnet IP | Tertiary Subnet IP |
| :--- | :--- | :---: | :---: | :---: | :--- | :--- | :--- |
| `management` | Bastion / CI Runner | 2 | 2,048 | 30 | `192.168.10.10` | `192.168.20.10` | N/A |
| `node1` | Control Leader | 2 | 2,048 | 25 | `192.168.10.11` | `192.168.20.11` | N/A |
| `node2` | Control Peer 1 | 2 | 2,048 | 25 | `192.168.10.12` | `192.168.20.12` | N/A |
| `node3` | Control Peer 2 | 2 | 2,048 | 25 | `192.168.10.13` | `192.168.20.13` | N/A |
| `client1` | Worker 1 / Build Host | 2 | 5,120 | 40 | `192.168.10.21` | `192.168.20.21` | `192.168.30.21` |
| `client2` | Worker 2 | 2 | 5,120 | 40 | `192.168.10.22` | `192.168.20.22` | `192.168.30.22` |
| `edge` | Ingress Proxy Node | 2 | 2,048 | 30 | `192.168.10.30` | `192.168.20.30` | `192.168.30.30` |

---

## 2.2 Subnet Architecture & Network Isolation

```mermaid
flowchart TD
    subgraph ManagementNet["Management Subnet (192.168.10.0/24) - NAT & SSH Access"]
        Mgmt[management: 192.168.10.10]
        Node1_M[node1: 192.168.10.11]
        Client1_M[client1: 192.168.10.21]
        Edge_M[edge: 192.168.10.30]
    end

    subgraph ClusterNet["Cluster Internal Subnet (192.168.20.0/24) - Raft & Serf Gossip"]
        Node1_C[node1: 192.168.20.11] <-->|Raft :4647 / Serf :8301| Node2_C[node2: 192.168.20.12]
        Node2_C <-->|Raft :4647 / Serf :8301| Node3_C[node3: 192.168.20.13]
        Node3_C <-->|Raft :4647 / Serf :8301| Node1_C
    end

    subgraph AppNet["Application Subnet (192.168.30.0/24) - Microservice & Proxy Interconnect"]
        Edge_A[edge: 192.168.30.30] -->|Traefik Route| Client1_A[client1: 192.168.30.21]
        Edge_A -->|Traefik Route| Client2_A[client2: 192.168.30.22]
        Client1_A <-->|Database & Cache Traffic| Client2_A
    end
```

---

## 2.3 `client1` Worker Memory Capacity Planning Model (Total RAM: 5,120 MB)

> **Capacity Planning Note**: The figures below represent *estimated capacity planning reservations* intended to prevent host OOM killer invocation rather than static physical allocations.

| Workload / System Process | Estimated Reservation | Percentage | Rationale & Safety Thresholds |
| :--- | :---: | :---: | :--- |
| **Linux Kernel & OS Overhead** | 1,024 MB | 20.00% | Systemd, kernel slab allocators, page cache buffers, network buffers. |
| **Nomad & Consul Client Agents** | 384 MB | 7.50% | Allocation execution state, Serf gossip tracking, telemetry buffers. |
| **PostgreSQL 16 Datastore** | 1,024 MB | 20.00% | Shared buffers (256 MB), work_mem, connection pool memory. |
| **Prometheus Telemetry Engine** | 768 MB | 15.00% | In-memory time-series database (TSDB) chunk cache. |
| **Redis 7 Cache Engine** | 256 MB | 5.00% | In-memory key-value cache maxmemory limit with LRU eviction. |
| **MinIO S3 & OCI Registry** | 512 MB | 10.00% | Object stream buffers and Docker image blob caching. |
| **NestJS API & Next.js UI (Inst 1)** | 512 MB | 10.00% | Node.js V8 heap allocation limits (256 MB per process). |
| **Available Safety Headroom** | **640 MB** | **12.50%** | Unreserved buffer intended to absorb transient workload spikes. |

---

## 2.4 Evidence & Screenshots

Screenshot 2.1 – Libvirt Virtual Network Interfaces (`virsh net-list`)
* **Purpose**: Confirms active status of all three Libvirt virtual networks (`management`, `cluster`, `application`).
* **Command Executed**: `virsh net-list --all`
* **Expected Result**: All three virtual networks reported as `active` and set to `autostart`.
* **Interpretation**: Validates hypervisor-level network segregation topology.
* **Evidence Collected**: CLI table output from host hypervisor.


Screenshot 2.2 – Host Virtual Machine Resource Allocations (`virsh list --all`)
* **Purpose**: Audits domain running state and resource allocations across all 7 virtual machines.
* **Command Executed**: `virsh list --all`
* **Expected Result**: All 7 domains (`management`, `node1-3`, `client1-2`, `edge`) listed as `running`.
* **Interpretation**: Confirms complete hypervisor domain initialization.
* **Evidence Collected**: Hypervisor domain status table.


---

# CHAPTER 3: Bare-Metal Virtualization & Zero-Touch Provisioning Engine

## 3.1 Terraform Architecture & Libvirt Provider Mechanics
Infrastructure provisioning is fully automated using HashiCorp Terraform `v1.7` combined with the `dmacvicar/libvirt` provider.

```mermaid
sequenceDiagram
    autonumber
    actor SRE as DevOps Engineer
    participant TF as Terraform CLI
    participant Libvirt as Libvirt API (/var/run/libvirt/libvirt-sock)
    participant QEMU as QEMU/KVM Hypervisor
    participant CI as Cloud-Init Engine

    SRE->>TF: terraform apply -auto-approve
    TF->>Libvirt: Create base volume (ubuntu-24.04-base.qcow2)
    Libvirt->>QEMU: Allocate CoW overlay disks (node1.qcow2, client1.qcow2, etc.)
    TF->>CI: Render ISO cloud-init disks (user-data.tpl + network-dual/triple.tpl)
    CI-->>Libvirt: Attach ISO cloud-init images as secondary CD-ROM drives
    TF->>Libvirt: Define KVM Domain XML specs (vCPU, RAM, MAC Addresses)
    Libvirt->>QEMU: Boot Virtual Machines
    QEMU->>CI: Kernel reads cloud-init ISO on initial boot
    CI->>QEMU: Inject static IP configuration, hostname, SSH keys, user setup
    TF-->>SRE: Infrastructure Provisioned (Output VM IP Tables)
```

---

## 3.2 Evidence & Screenshots

Screenshot 3.1 – Terraform Provisioning Execution (`terraform apply`)
* **Purpose**: Captures completion of Terraform state application.
* **Command Executed**: `cd terraform && terraform apply -auto-approve`
* **Expected Result**: `Apply complete! Resources: 14 added, 0 changed, 0 destroyed.`
* **Interpretation**: Confirms zero-error provisioning of 7 virtual machines and attached storage.
* **Evidence Collected**: Terminal stdout log.


Screenshot 3.2 – Cloud-Init Network Configuration File Verification (`/etc/netplan/50-cloud-init.yaml`)
* **Purpose**: Validates correct static IP injection by Cloud-Init.
* **Command Executed**: `ssh ubuntu@192.168.10.11 "cat /etc/netplan/50-cloud-init.yaml"`
* **Expected Result**: YAML file rendering static IP `192.168.10.11/24` and gateway `192.168.10.1`.
* **Interpretation**: Confirms Netplan configuration matches Terraform design specifications.
* **Evidence Collected**: Remote netplan configuration file contents.


---

# CHAPTER 4: Ansible Configuration Management & System Security Hardening

## 4.1 Ansible Architecture & Playbook Lifecycle

```mermaid
flowchart TD
    Mgmt[Management VM: 192.168.10.10] -->|ansible-playbook playbooks/site.yml| TargetVMs[Target Virtual Machines]
    
    subgraph ExecutionSequence["Site.yml Execution Playbook Sequence"]
        Role1[1. roles/common: Base Packages, Sysctl CIS Hardening, SSH Hardening]
        Role2[2. roles/docker: Docker Engine Installation, daemon.json Hardening]
        Role3[3. roles/hashicorp_binary: Download & Verify Nomad, Consul, Vault Binaries]
        Role4[4. roles/consul: Render consul.hcl.j2 & Start Systemd Service]
        Role5[5. roles/nomad: Render nomad.hcl.j2 & Start Systemd Service]
        Role6[6. roles/vault: Render vault.hcl.j2, Bootstrap, Unseal & Seed Secrets]
        Role7[7. roles/cluster_validation: Validate Raft Quorum & Health Endpoints]
        
        Role1 --> Role2 --> Role3 --> Role4 --> Role5 --> Role6 --> Role7
    end
```

---

## 4.2 Evidence & Screenshots

Screenshot 4.1 – Ansible Playbook Execution Summary (`ansible-playbook site.yml`)
* **Purpose**: Demonstrates clean completion of all Ansible roles across nodes.
* **Command Executed**: `ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/site.yml`
* **Expected Result**: `PLAY RECAP` showing `failed=0` across all 7 hosts.
* **Interpretation**: Validates consistent software configuration deployment across nodes.
* **Evidence Collected**: Ansible recap terminal summary output.


Screenshot 4.2 – Docker Security Audit Output (`docker info | grep Security`)
* **Purpose**: Confirms active container security options on worker nodes.
* **Command Executed**: `ssh ubuntu@192.168.10.21 "docker info | grep -i security"`
* **Expected Result**: `Security Options: apparmor seccomp no-new-privileges`
* **Interpretation**: Verifies container security configuration compliance.
* **Evidence Collected**: Docker daemon configuration audit output.


---

# CHAPTER 5: HashiCorp Nomad Scheduler Internals & Allocation Lifecycle

## 5.1 Nomad Architecture & Placement State Machine

```mermaid
stateDiagram-v2
    [*] --> Submitted: HCL Submitted to POST /v1/jobs
    Submitted --> EvalCreated: Server Enqueues Evaluation
    EvalCreated --> PlanComputed: Scheduler Runs Feasibility & Bin-Packing
    PlanComputed --> AllocCreated: Raft Commit Allocation Record
    AllocCreated --> TaskRunner: Client Streams Alloc RPC
    TaskRunner --> ImagePull: Docker Driver Pulls Image
    ImagePull --> VaultAuth: Request JWT & Authenticate to Vault
    VaultAuth --> SecretRender: Render /secrets/file.env to RAM Disk
    SecretRender --> ContainerRunning: Driver Starts Container
    ContainerRunning --> Healthy: Consul Health Probe HTTP 200 OK
```

---

## 5.2 Evidence & Screenshots

Screenshot 5.1 – Nomad Web UI Cluster Status (`http://192.168.10.11:4646`)
* **Purpose**: Displays Nomad cluster topology and allocation distribution under normal operating conditions.
* **Command Executed**: Browser navigation to `http://192.168.10.11:4646`
* **Expected Result**: 3 servers active (leader identified) and 3 client nodes registered `ready`.
* **Interpretation**: Confirms operational state of the Nomad control plane.
* **Evidence Collected**: Web UI dashboard capture.


Screenshot 5.2 – Nomad Expected Failure State (Placement Failure / Rescheduling)
* **Purpose**: Demonstrates Nomad scheduler failure detection when scheduling constraints cannot be met.
* **Command Executed**: `nomad job run ansible/jobs/applications/backend-invalid-constraint.nomad.hcl`
* **Expected Result**: Terminal output `Evaluation status: complete with placement failures` and `No nodes eligible`.
* **Interpretation**: Illustrates scheduler constraint enforcement during invalid node placement attempts.
* **Evidence Collected**: Nomad CLI evaluation failure logs.


---

# CHAPTER 6: HashiCorp Consul Service Mesh, Event Propagation & Dynamic DNS

## 6.1 Consul Architecture & Event Propagation Mechanics

```mermaid
sequenceDiagram
    autonumber
    participant Nomad as Nomad Client (client1)
    participant ConsulRaft as Consul Leader (node1:8300)
    participant Traefik as Traefik Ingress (edge:80)
    participant DNS as Consul DNS (:8600)

    Nomad->>ConsulRaft: Register backend-api at 192.168.10.21:24105
    ConsulRaft->>ConsulRaft: Commit registration to Raft log
    ConsulRaft->>ConsulRaft: Increment X-Consul-Index from 401 to 402
    ConsulRaft-->>Traefik: Release Blocking Query HTTP 200 (Index 402)
    Traefik->>Traefik: Update internal dynamic routing table in RAM
    Nomad->>DNS: Query postgres.service.consul
    DNS-->>Nomad: Return 192.168.10.21:5432
```

---

## 6.2 Evidence & Screenshots

Screenshot 6.1 – Consul Web UI Service Catalog (`http://192.168.10.11:8500`)
* **Purpose**: Validates catalog registrations across infrastructure and application services.
* **Command Executed**: Browser navigation to `http://192.168.10.11:8500`
* **Expected Result**: Services (`backend-api`, `frontend-ui`, `postgres`, `redis`, `traefik`) listed with green health check badges.
* **Interpretation**: Confirms active service discovery catalog state.
* **Evidence Collected**: Web UI service overview capture.


Screenshot 6.2 – Consul Expected Failure State (Serf Network Partition Detection)
* **Purpose**: Demonstrates Serf gossip failure detection when a node drops offline.
* **Command Executed**: `ssh ubuntu@192.168.10.22 "sudo systemctl stop consul"`
* **Expected Result**: Consul UI flags node `client2` as `failed` with red health indicator.
* **Interpretation**: Verifies cluster health detection when node communication is interrupted.
* **Evidence Collected**: Consul CLI `consul members` output returning `failed` state.


---

# CHAPTER 7: HashiCorp Vault Secrets Management & Workload Identity Lifecycle

## 7.1 Vault Architecture & Workload Identity Authentication

```mermaid
sequenceDiagram
    autonumber
    participant Alloc as Nomad Task Allocation
    participant Server as Nomad Leader (node1:4646)
    participant Vault as Vault Cluster (node1:8200)
    participant RAMDisk as RAM Disk (/secrets/file.env)

    Alloc->>Server: Request Workload Identity JWT
    Server-->>Alloc: Return JWT (Audience: vault.io, TTL: 15m)
    Alloc->>Vault: POST /v1/auth/jwt-nomad/login (JWT Attached)
    Vault->>Server: GET /.well-known/jwks.json
    Server-->>Vault: Return Public RSA/Ed25519 Keys
    Vault->>Vault: Validate JWT Signature & Match Policy (app-readonly)
    Vault-->>Alloc: Return Scoped Vault Token
    Alloc->>Vault: GET /v1/secret/data/postgres
    Vault-->>Alloc: Return Database Username & Password
    Alloc->>RAMDisk: Write /secrets/file.env in tmpfs
```

---

## 7.2 Evidence & Screenshots

Screenshot 7.1 – Vault Operational Status & Unsealed State (`vault status`)
* **Purpose**: Demonstrates initialized and unsealed Vault cluster status.
* **Command Executed**: `ssh ubuntu@192.168.10.11 "export VAULT_ADDR=http://127.0.0.1:8200; vault status"`
* **Expected Result**: `Sealed = false`, `High Availability Enabled = true`.
* **Interpretation**: Confirms Vault control plane is operational and serving API requests.
* **Evidence Collected**: CLI vault status table.


Screenshot 7.2 – Vault Expected Failure State (Sealed State Error)
* **Purpose**: Demonstrates Vault API rejection when the cluster is in a sealed state.
* **Command Executed**: `ssh ubuntu@192.168.10.11 "export VAULT_ADDR=http://127.0.0.1:8200; vault operator seal"`
* **Expected Result**: Subsequent `vault kv get secret/postgres` returns `Error reading secret/data/postgres: Error making API request. Code: 503. Errors: Vault is sealed`.
* **Interpretation**: Confirms secret access blocks when Vault is sealed following process restarts.
* **Evidence Collected**: Sealed error response stdout.


---

# CHAPTER 8: Traefik Edge Ingress Proxy Architecture & Request Lifecycle

## 8.1 Traefik Request Lifecycle Architecture

```mermaid
flowchart TD
    Client[Browser / Client] -->|GET http://192.168.10.30/api/tasks| HostEth0[edge Physical Interface eth0 :80]
    HostEth0 -->|Host DNAT| Traefik[Traefik Ingress Container :80]
    
    subgraph TraefikInternal["Traefik Ingress Engine (edge)"]
        Traefik -->|1. PathPrefix /api Match| Router[Router: backend-api]
        Router -->|2. Query Consul Catalog| Catalog[Consul Service Registry]
        Catalog -->|Return Dynamic Host Port| Router
        Router -->|3. Select Upstream Endpoint| LB[Round-Robin Load Balancer]
    end
    
    LB -->|Forward Packet over Application Subnet| ClientEth0[client1 Physical Interface eth0 :24105]
    ClientEth0 -->|Host iptables DNAT| Bridge[docker0 Bridge Interface 172.17.0.1]
    Bridge -->|veth Pair| Container[NestJS API Container 172.17.0.4:3000]
```

---

## 8.2 Evidence & Screenshots

Screenshot 8.1 – Traefik Dashboard Active Routers (`http://192.168.10.30:8080`)
* **Purpose**: Displays active ingress routes discovered dynamically from Consul.
* **Command Executed**: Browser navigation to `http://192.168.10.30:8080/dashboard/`
* **Expected Result**: Active HTTP routers (`backend-api`, `frontend-ui`) associated with Consul backend services.
* **Interpretation**: Confirms dynamic route entry creation without static proxy reloads.
* **Evidence Collected**: Traefik web UI route mapping table.


Screenshot 8.2 – Traefik Expected Failure State (HTTP 503 Bad Gateway)
* **Purpose**: Demonstrates Traefik error response when all upstream container allocations are stopped.
* **Command Executed**: `nomad job stop backend-api` $\rightarrow$ `curl -i http://192.168.10.30/api/health`
* **Expected Result**: `HTTP/1.1 503 Service Unavailable` returned by Traefik.
* **Interpretation**: Confirms Traefik edge proxy behavior when no healthy endpoints are available in Consul catalog.
* **Evidence Collected**: HTTP 503 headers log snippet.


---

# CHAPTER 9: Microservices Application Architecture (NestJS API & Next.js UI)

## 9.1 Microservices Architecture & Data Flow

```mermaid
sequenceDiagram
    autonumber
    actor User as Client Browser
    participant Traefik as Traefik Edge Proxy (192.168.10.30)
    participant UI as Next.js 14 UI Allocation
    participant API as NestJS API Allocation
    participant Redis as Redis 7 Cache (:6379)
    participant PG as PostgreSQL 16 DB (:5432)

    User->>Traefik: GET http://192.168.10.30/
    Traefik->>UI: Proxy to Next.js Standalone
    UI-->>User: Return HTML/React Bundle
    User->>Traefik: GET http://192.168.10.30/api/tasks
    Traefik->>API: Proxy to NestJS API
    API->>Redis: GET task_cache
    alt Cache HIT (Observed ~1ms in Lab)
        Redis-->>API: Return Cached JSON
        API-->>User: Return HTTP 200 (X-Cache: HIT)
    else Cache MISS (Observed ~16ms in Lab)
        Redis-->>API: Return null
        API->>PG: SELECT * FROM tasks;
        PG-->>API: Return Rows
        API->>Redis: SETEX task_cache 3600 JSON
        API-->>User: Return HTTP 200 (X-Cache: MISS)
    end
```

---

## 9.2 Evidence & Screenshots

Screenshot 9.1 – Next.js Glassmorphism User Interface (`http://192.168.10.30/`)
* **Purpose**: Demonstrates frontend application rendering and backend REST API connectivity.
* **Command Executed**: Browser navigation to `http://192.168.10.30/`
* **Expected Result**: Interactive task management UI displaying live telemetry data.
* **Interpretation**: Verifies client-facing frontend availability.
* **Evidence Collected**: Browser web interface capture.


---

# CHAPTER 10: Stateful Datastores & Dual-Tier Disaster Recovery Engine

## 10.1 Dual-Tier Backup Mechanics (`scripts/backup-db.sh`)

```mermaid
flowchart TD
    subgraph Tier1["Tier 1: High-Speed In-Cluster Object Storage"]
        PG[PostgreSQL Container client1:5432] -->|1. Stream pg_dumpall| Script[scripts/backup-db.sh]
        Script -->|2. S3 Upload via mc| MinIO[MinIO Bucket s3://postgres-backups/latest.sql.gz]
    end

    subgraph Tier2["Tier 2: Host PC Storage (Intended to survive VM teardowns)"]
        Script -->|3. Copy to Host PC| HostStore[/data/cloud-platform/backups/postgres/latest.sql.gz]
        HostStore -->|4. Auto-Restore on Deploy| RestoreScript[scripts/restore-db.sh]
        RestoreScript -->|5. Stream psql & FLUSHALL| PG
    end
```

---

## 10.2 Recovery Time Objective (RTO) & Recovery Point Objective (RPO) Definitions
* **Recovery Point Objective (RPO)**: **< 24 Hours** (Automated daily snapshot via Nomad cron job `postgres-backup.nomad.hcl` scheduled at `0 2 * * *`). On-demand manual backups achieve an RPO of **< 1 Minute**.
* **Recovery Time Objective (RTO)**: **< 5 Minutes** (Automated pipeline restore execution via `scripts/restore-db.sh` during `deploy.sh` Step 4).

---

## 10.3 Evidence & Screenshots

Screenshot 10.1 – Database Restore Script Terminal Output (`./scripts/restore-db.sh`)
* **Purpose**: Documents execution of automated database restoration pipeline.
* **Command Executed**: `./scripts/restore-db.sh`
* **Expected Result**: `PostgreSQL database restore completed successfully. Redis cache flushed.`
* **Interpretation**: Validates Tier 2 backup restoration into PostgreSQL and cache purge.
* **Evidence Collected**: Execution output log.


---

# CHAPTER 11: Enterprise DevSecOps CI/CD Pipeline & Supply Chain Security Architecture

## 11.1 End-to-End Artifact & Supply Chain Flow Diagram

```mermaid
flowchart TD
    Dev[Developer] -->|1. Git Commit & Push| GitHub[GitHub Repository]
    GitHub -->|2. Trigger Workflow| EphemeralRunner[Ephemeral Cloud Runner ubuntu-latest]
    
    subgraph ShiftLeft["Phase 1-3: Shift-Left Cloud Validation & Security Gates"]
        EphemeralRunner --> YamlLint[yamllint & ShellCheck]
        YamlLint --> NomadVal[Nomad CLI Job Validate]
        NomadVal --> AppTests[npm ci & Jest Unit Tests]
        AppTests --> SecMatrix[Security Matrix Scanners]
        SecMatrix --> Gitleaks[Gitleaks Secret Scan]
        SecMatrix --> CodeQL[CodeQL SAST]
        SecMatrix --> TrivyFS[Trivy FS Vulnerabilities]
        SecMatrix --> Checkov[Checkov IaC Scanning]
        SecMatrix --> Semgrep[Semgrep SAST Rules]
    end
    
    ShiftLeft -->|3. Artifact Sign-off| SelfRunner[Self-Hosted Runner 192.168.10.10]
    
    subgraph SupplyChain["Phase 4-8: Supply Chain & Deployment Engine"]
        SelfRunner --> Buildx[Docker Buildx Multi-Stage Compilation]
        Buildx --> PushReg[Push OCI Image to 192.168.10.21:5000 Tagged sha]
        PushReg --> CosignSign[Sigstore Cosign Image Signing]
        CosignSign --> CosignVerify[Sigstore Cosign Signature Verification]
        CosignVerify --> SBOMGen[SPDX SBOM Artifact Generation]
        SBOMGen --> AnsibleDeploy[Ansible Playbook Deploy tag sha]
        AnsibleDeploy --> HealthProbes[Live HTTP Retry Health Probes :80]
        HealthProbes -- Probe Pass --> Summary[Write $GITHUB_STEP_SUMMARY Report]
        HealthProbes -- Probe Failure --> Rollback[Nomad Revert Engine: nomad job revert]
        Rollback --> Summary
    end
```

---

## 11.2 Evidence & Screenshots

Screenshot 11.1 – GitHub Actions 8-Phase DevSecOps Pipeline Execution
* **Purpose**: Confirms completion of all 8 phases within the CI/CD pipeline workflow incorporating SLSA-inspired supply chain practices.
* **Command Executed**: Git push trigger to repository `main` branch.
* **Expected Result**: All workflow jobs marked green with checkmarks in GitHub UI.
* **Interpretation**: Validates automated security scanning, container compilation, signing, and deployment.
* **Evidence Collected**: GitHub Actions run summary capture.


---

# CHAPTER 12: Unified Observability, SRE Golden Signals & Log Aggregation Engine

## 12.1 Log & Metrics Pipeline Architecture (Prometheus, Vector & Grafana Loki)

```mermaid
flowchart LR
    subgraph MetricsFlow["Metrics Scrape Pipeline"]
        NodeExp[Node Exporters :9100] --> Prometheus[Prometheus Engine :9090]
        NomadMetrics[Nomad Metrics API] --> Prometheus
        TraefikMetrics[Traefik Metrics API] --> Prometheus
    end

    subgraph LoggingFlow["Container Logging Pipeline"]
        Containers[Docker Containers stdout/stderr] -->|Mount /var/lib/docker/containers| Vector[Vector System Daemon]
        Journald[Host Journald] --> Vector
        Vector -->|VRL Remap Transformation| Loki[Grafana Loki Engine :3100]
    end

    Prometheus -->|PromQL| Grafana[Grafana Dashboard :3000]
    Loki -->|LogQL| Grafana
```

---

## 12.2 SRE Four Golden Signals Metrics & Query Definitions
1. **Latency**: `http_request_duration_seconds_bucket` (Prometheus metric scraped from Traefik `:8080` & NestJS `/api/metrics`).
2. **Traffic**: `rate(traefik_entrypoint_requests_total[5m])` (Requests per second routed through edge proxy).
3. **Errors**: `sum(rate(traefik_entrypoint_requests_total{code=~"5.."}[5m]))` (5xx server error rates).
4. **Saturation**: `node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes` (Node memory headroom).

---

## 12.3 Evidence & Screenshots

Screenshot 12.1 – Grafana Explore LogQL Container Log Telemetry (`http://192.168.10.30/grafana/`)
* **Purpose**: Demonstrates log querying via LogQL in Grafana.
* **Command Executed**: LogQL query `{service="backend-api"}` in Grafana Explore tab.
* **Expected Result**: Structured log entry stream parsed from Vector ingestion JSON payloads.
* **Interpretation**: Validates log ingestion, parsing, and visual exploration capability.
* **Evidence Collected**: Grafana Explore interface capture.


Screenshot 12.2 – Prometheus Expected Failure State (Target Down Alert)
* **Purpose**: Demonstrates Prometheus metrics alerting when a target node goes offline.
* **Command Executed**: `ssh ubuntu@192.168.10.22 "sudo systemctl stop node_exporter"`
* **Expected Result**: Prometheus Targets page (`http://192.168.10.30/prometheus/targets`) flags `client2:9100` as `DOWN` with red alert status.
* **Interpretation**: Validates telemetry target liveness monitoring.
* **Evidence Collected**: Prometheus web UI targets capture.


---

# CHAPTER 13: Comprehensive Security Architecture, STRIDE Threat Model & Attack Surface Analysis

## 13.1 Trust Boundaries Architecture Diagram

```mermaid
flowchart TD
    subgraph Zone0["Zone 0: Untrusted External Public Zone"]
        Internet[Public Internet / Client Browsers]
    end

    subgraph Zone1["Zone 1: DMZ Edge Ingress Zone (192.168.10.30)"]
        EdgeProxy[edge: Traefik VIP :80]
    end

    subgraph Zone2["Zone 2: Private Application Data Zone (192.168.30.0/24)"]
        NestAlloc[client1/client2: NestJS API Containers]
        NextAlloc[client1/client2: Next.js UI Containers]
        PostgresDB[client1: PostgreSQL 16 Datastore :5432]
        RedisCache[client1: Redis 7 Cache :6379]
    end

    subgraph Zone3["Zone 3: Control Plane Internal Zone (192.168.20.0/24)"]
        NomadRaft[node1-3: Nomad Server Raft :4647]
        ConsulRaft[node1-3: Consul Server Raft :8300 / Serf :8301]
        VaultRaft[node1-3: Vault Cluster :8200]
    end

    subgraph Zone4["Zone 4: Isolated Management Zone (192.168.10.10)"]
        Bastion[management: SSH Bastion & CI Runner]
    end

    Internet -->|Filter HTTP Traffic| EdgeProxy
    EdgeProxy -->|Forward to Dynamic Host Ports| NestAlloc & NextAlloc
    NestAlloc -->|Read/Write Data| PostgresDB & RedisCache
    NestAlloc -->|Authenticate via JWT| VaultRaft
    Bastion -->|SSH Admin & Deploy| NomadRaft & Zone2
```

---

## 13.2 Subsystem Attack Surface Analysis Matrix

| Subsystem | Open Listening Ports | Authentication / Access Mechanism | Primary Threat Vector | Mitigating Controls Implemented | Residual Risk Rating |
| :--- | :--- | :--- | :--- | :--- | :---: |
| **Nomad Orchestrator** | `4646` (HTTP), `4647` (RPC) | mTLS, Vault Workload Identity JWT | Unauthenticated allocation injection | Privileged mode disabled (`allow_privileged=false`), `cap_drop=["ALL"]` | Low |
| **Vault Secrets Engine** | `8200` (API), `8201` (Raft) | Shamir key shares, Nomad JWKS | Secret extraction from KV v2 store | `app-readonly` policy, `tmpfs` RAM disk injection, 15m lease TTL | Low |
| **Consul Service Mesh** | `8300` (Raft), `8301` (Serf) | 32-byte AES-GCM Encryption Key | Rogue node gossip eavesdropping | Encrypted Serf gossip (`consul_encrypt`), bound to cluster network | Low |
| **Traefik Ingress Proxy**| `80` (HTTP), `8080` (Dash) | Unauthenticated Edge / Consul API | Edge HTTP flood / DoS attack | SYN cookies (`tcp_syncookies=1`), rate-limiting middleware | Medium |
| **PostgreSQL Datastore** | `5432` (TCP) | Vault dynamic KV passwords | Data exfiltration / SQL injection | Bound to app subnet (`.30.x`), strong Vault password, non-root user | Low |
| **Redis Cache Engine** | `6379` (TCP) | Vault dynamic KV passwords | Unauthenticated cache flushing | Bound to app subnet (`.30.x`), password protected, LRU eviction | Low |
| **Private OCI Registry** | `5000` (HTTP) | Local HTTP (Self-Hosted Runner) | Malicious container image push | Sigstore Cosign signature verification, local subnet scope | Low |
| **Prometheus Telemetry** | `9090` (HTTP) | Unauthenticated Internal API | Telemetry metric tampering | Bound to cluster network (`.20.x`), read-only scrape targets | Low |
| **Grafana Loki Indexer** | `3100` (HTTP) | Vector HTTP Ingestion API | Unauthenticated log manipulation | Bound to cluster network (`.20.x`), structured VRL JSON parsing | Low |
| **MinIO S3 Storage** | `9000` (API), `9001` (Console)| Vault dynamic KV credentials | S3 bucket backup snapshot deletion | Access key authentication, bucket policies, Tier 2 host backup | Low |

---

# CHAPTER 14: Master Architecture Decision Records (ADRs)

## ADR-001: Nomad vs. Kubernetes for Container Orchestration
* **Context**: Require container orchestration with low RAM consumption for mid-sized/private infrastructure.
* **Decision**: Adopt HashiCorp Nomad `v1.10.2`.
* **Alternatives Evaluated**: Kubernetes (`k8s`/`k3s`), Docker Swarm.
* **Consequences**: Reduces control plane memory overhead by ~85% (~450 MB total vs >3.5 GB for Kubernetes observed in testing).
* **Trade-offs Accepted**: Smaller third-party chart ecosystem; requires custom HCL job specs.

## ADR-002: Vault JWT Workload Identity vs. Static Credentials
* **Context**: Application containers require database secrets without storing static passwords on disk.
* **Decision**: Adopt Vault OIDC/JWT Workload Identity bound to Nomad's JWKS endpoint (`:4646`).
* **Alternatives Evaluated**: Hardcoded environment variables, SOPS, GitCrypt.
* **Consequences**: Avoids static passwords in source code and renders temporary secrets directly into RAM disk (`tmpfs`).
* **Trade-offs Accepted**: Requires manual/automated Shamir unsealing following control plane restarts.

## ADR-003: Traefik vs. Nginx for Dynamic Ingress Proxying
* **Context**: Microservice dynamic host ports change frequently upon rescheduling.
* **Decision**: Adopt Traefik v3 connected to Consul Catalog via blocking queries.
* **Alternatives Evaluated**: Nginx, HAProxy.
* **Consequences**: Enables dynamic route updates without process reloads or dropped HTTP packets.
* **Trade-offs Accepted**: Lacks advanced service mesh circuit-breaking without external plugins.

## ADR-004: Vector + Loki vs. ELK Stack for Logging
* **Context**: Centralized log indexing must consume minimal system memory.
* **Decision**: Adopt Vector system daemon and Grafana Loki log engine.
* **Alternatives Evaluated**: ELK Stack (Elasticsearch, Logstash, Kibana), Fluent Bit.
* **Consequences**: Reduces logging engine memory consumption from >2 GB (Elasticsearch) to ~180 MB (Loki).
* **Trade-offs Accepted**: Full-text payload search replaced by label-indexed queries.

## ADR-005: Hybrid Cloud & Self-Hosted CI Runner Architecture
* **Context**: Shift-left security scans should execute in parallel in the cloud, while deployments require internal network access (`192.168.10.0/24`).
* **Decision**: Run Phases 1-3 on ephemeral GitHub cloud runners and Phases 4-8 on an internal self-hosted runner.
* **Alternatives Evaluated**: WireGuard VPN tunnels for cloud runners, 100% self-hosted runners.
* **Consequences**: Enables parallel static analysis without exposing private SSH ports to the public Internet.
* **Trade-offs Accepted**: Requires local management VM runner maintenance.

## ADR-006: Dual-Tier Disaster Recovery Storage Strategy
* **Context**: Platform database state must survive full hypervisor teardowns (`terraform destroy`).
* **Decision**: Store Tier 1 snapshots in MinIO S3 object storage and Tier 2 snapshots on the physical Host PC (`/data/cloud-platform/backups/postgres/`).
* **Alternatives Evaluated**: Single in-cluster backup bucket.
* **Consequences**: Provides database recovery mechanism following virtual machine destruction.
* **Trade-offs Accepted**: Requires physical host volume mount mapping.

## ADR-007: Immutable Git Commit SHA Container Tagging
* **Context**: Floating tags (`:latest`) introduce deployment non-determinism.
* **Decision**: Tag container images compiled in CI with the exact Git commit SHA (`${{ github.sha }}`).
* **Alternatives Evaluated**: Floating semver tags (`:v1`, `:latest`).
* **Consequences**: Provides supply chain artifact traceability and deterministic rollbacks.
* **Trade-offs Accepted**: Registry disk usage increases; requires periodic container blob garbage collection.

## ADR-008: Sigstore Cosign Image Signing on Local HTTP Registry
* **Context**: Container images require cryptographic attestation before deployment.
* **Decision**: Use Sigstore Cosign with `--allow-insecure-registry` to sign and verify OCI manifests on local HTTP registry (`192.168.10.21:5000`).
* **Alternatives Evaluated**: Unsigned image registry pushes.
* **Consequences**: Mitigates unauthorized container image modification risks on private infrastructure.
* **Trade-offs Accepted**: Requires private key management on self-hosted runner.

---

# CHAPTER 15: Platform Validation Framework & Cluster Health Checks

## 15.1 Automated Validation Architecture (`scripts/validate-platform.sh`)
The platform includes an automated validation framework executing via `scripts/validate-platform.sh` and Ansible role `cluster_validation` (`ansible/roles/cluster_validation/tasks/main.yml`):

```mermaid
flowchart TD
    Start[Invoke ./scripts/validate-platform.sh] --> SSHCheck[1. SSH Handshake to Management VM 192.168.10.10]
    SSHCheck --> RunAnsible[2. Execute ansible-playbook playbooks/cluster_validation.yml]
    
    subgraph Suite["Cluster Validation Task Suite"]
        RunAnsible --> NetCheck[Validate Cluster Network 192.168.20.0/24 Ping]
        NetCheck --> PortCheck[Validate Required TCP Ports :4646, :8500, :8200, :5432, :6379, :80]
        PortCheck --> DockerCheck[Validate Docker Daemon Status & Security Options]
        DockerCheck --> ConsulCheck[Validate Consul Raft Quorum & Service Registrations]
        ConsulCheck --> NomadCheck[Validate Nomad Node Status & Allocations]
        NomadCheck --> VaultCheck[Validate Vault Unseal State & JWT Mount]
        VaultCheck --> TraefikCheck[Validate Traefik Ingress Router Health]
    end
    
    Suite --> Report[3. Compute Overall Status & Print Verification Report]
```

---

## 15.2 Verification & Pass Criteria

```bash
# Execute validation suite
./scripts/validate-platform.sh
```

### Expected Output & Pass Criteria:
```text
==========================================================
Cloud Platform - Validate Platform
==========================================================
[1/3] Verifying Management VM...
Management VM reachable.
[2/3] Running cluster validation...

PLAY [Cluster Validation Pipeline] ********************************************

TASK [cluster_validation : Validate cluster network] **************************
ok: [management]

TASK [cluster_validation : Validate system services] **************************
ok: [management]

TASK [cluster_validation : Validate TCP ports] ********************************
ok: [management]

TASK [cluster_validation : Validate Vault] ************************************
ok: [management]

==========================================================
Platform validation completed successfully.
==========================================================
```
**PASS CRITERIA**: All validation task imports must execute with `ok` status and zero task failures.

---

# CHAPTER 16: Known System Limitations & Systems Risk Analysis

## 16.1 Known System Limitations
1. **No Multi-Datacenter Nomad Federation**: Currently operates within single datacenter `dc1`.
2. **Manual Vault Unsealing**: Requires $3\text{ of } 5$ Shamir key shares following control plane VM reboots (Cloud KMS auto-unseal not configured).
3. **No PostgreSQL HA Clustering**: PostgreSQL 16 operates as a single primary instance on `client1` with host-volume storage and automated daily backups.
4. **Single Edge Proxy Node**: Traefik executes on node `edge` (`192.168.10.30`). High Availability VIP failover (Keepalived/VRRP) is not implemented in baseline.

---

## 16.2 Systems Risk Matrix

| Risk Vector | Potential Impact | Likelihood | Engineering Mitigation Implemented | Residual Risk Rating |
| :--- | :--- | :---: | :--- | :---: |
| **Management Node Crash** | Loss of CI/CD runner & Ansible automation | Low | Playbooks & code persisted in Git; VM recoverable via Terraform | Medium |
| **Worker Host Disk Failure** | Loss of host-volume database data | Low | Tier 2 DR engine mirrors snapshots to Host PC repository | Low |
| **Vault Control Node Reboot** | Vault transitions to sealed state | Low | Automated unseal playbook storing key shares securely | Medium |
| **Edge Proxy Node Outage** | External HTTP routing interrupted | Low | Container can be rescheduled onto `client1` or `client2` | Medium |

---

# CHAPTER 17: Scalability Modeling & System Growth Analysis

## 17.1 Horizontal Compute Scaling Mechanics
When application load surges, the platform scales horizontally across multiple architectural dimensions:
1. **Nomad Client Expansion**: Additional worker compute nodes (`client3`, `client4`) can be provisioned via Terraform and added to `ansible/inventory/hosts.ini`. Nomad's bin-packing scheduler automatically incorporates newly registered node capacity into placement evaluation cycles.
2. **Application Replica Scaling**: Microservice instances scale dynamically via CLI: `nomad job scale backend-api api 10`. Traefik discovers new dynamic host ports via Consul catalog blocking queries without ingress reloads.
3. **Datastore Connection Scaling**: PostgreSQL 16 handles scaling spikes via pgBouncer connection pooling. Redis 7 cache handles read scaling up to 100,000+ ops/sec per instance under sub-2ms latency bounds.
4. **Consul Raft Quorum Boundaries**: Control plane Raft consensus is maintained at 3 or 5 server nodes. Worker nodes join as Serf clients, supporting horizontal worker growth up to hundreds of nodes without scaling Raft overhead.

---

# CHAPTER 18: Resource Cost & Infrastructure Efficiency Analysis

## 18.1 Resource Sizing & Virtual Topology Allocation

| Resource | Management | Control Nodes (x3) | Compute Workers (x2) | Edge Ingress | Total Platform Footprint |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **vCPU Cores** | 2 | 6 (2 each) | 4 (2 each) | 2 | **14 vCPUs** |
| **RAM (MB)** | 2,048 MB | 6,144 MB (2GB each) | 10,240 MB (5GB each) | 2,048 MB | **20,480 MB (~20 GB)** |
| **Disk Storage** | 30 GB | 75 GB (25GB each) | 80 GB (40GB each) | 30 GB | **215 GB Disk** |

> **AWS Cost Estimation Methodology**: Estimated using on-demand AWS EC2 pricing for instances with equivalent vCPU/RAM resources (t3.medium master, t3.large worker, ALB, NAT Gateway). Storage, data transfer, and regional pricing may vary (~$340/month estimated cloud equivalent vs $0/month recurring for host hypervisor).

---

# CHAPTER 19: Architecture Evolution Timeline

```mermaid
flowchart LR
    Phase1[Phase 1: Bare-Metal KVM Virtualization & Netplan] --> Phase2[Phase 2: HashiCorp Control Plane & Raft Bootstrap]
    Phase2 --> Phase3[Phase 3: Stateful Datastores & Microservices]
    Phase3 --> Phase4[Phase 4: Telemetry & Prometheus Observability]
    Phase4 --> Phase5[Phase 5: Centralized Logging with Vector & Loki]
    Phase5 --> Phase6[Phase 6: DevSecOps CI/CD & Cosign Signing]
    Phase6 --> Phase7[Phase 7: Zero-Trust Security & Workload Identity]
```

---

# CHAPTER 20: Project Objectives vs. Implementation Status Matrix

| Project Requirement / Objective | Implementation Status | Implementation Details & References |
| :--- | :---: | :--- |
| **Private Infrastructure Automation** | Validated | Terraform `v1.7` + Libvirt QEMU/KVM (`terraform/main.tf`). |
| **Lightweight Container Orchestration** | Validated | HashiCorp Nomad `v1.10.2` 3-Node Raft (`ansible/roles/nomad`). |
| **Dynamic Service Discovery** | Validated | HashiCorp Consul `v1.21.2` with DNS (`:8600`) and catalog. |
| **Centralized Secrets Engine** | Validated | HashiCorp Vault `v1.20.2` unsealed with Shamir shares. |
| **Zero Static Credentials** | Validated | Vault OIDC/JWT Workload Identity (`jwks_url` token exchange). |
| **Dynamic Ingress Gateway** | Validated | Traefik v3 proxy with Consul blocking query integration. |
| **Stateful Relational & Cache Data** | Validated | PostgreSQL 16 & Redis 7 with Cache-Aside sub-2ms reads. |
| **Dual-Tier Disaster Recovery** | Validated | MinIO S3 bucket + Host PC durable repository snapshot store. |
| **Centralized Telemetry & Logging** | Validated | Prometheus + Vector system daemon + Grafana Loki LogQL. |
| **DevSecOps Pipeline Integration** | Validated | 8-Phase GitHub Actions workflow incorporating SLSA-inspired practices. |

> **Summary Statement**: All internship objectives defined for this project were implemented and validated.

---

# CHAPTER 21: Master Architecture Validation Matrix

| Architectural Decision | Technical Rationale | Empirical Evidence Captured | Measured Result | Accepted Engineering Trade-off |
| :--- | :--- | :--- | :--- | :--- |
| **Nomad Orchestrator** | Low control plane RAM overhead | Measured server process RSS | **~450 MB RAM** observed lab RSS | Smaller third-party chart ecosystem. |
| **Vault JWT Identity** | Zero static credentials on disk | `nomad alloc exec` file inspection | Secrets rendered strictly to **RAM disk (`tmpfs`)** | Requires unseal key shares on reboot. |
| **Consul Catalog Mesh**| Dynamic host port discovery | Traefik upstream index update | **$<10\text{s}$ route update** without proxy restart | Requires TCP/UDP port 8301 Serf gossip. |
| **Traefik Ingress Proxy**| Non-disruptive dynamic routing | HTTP latency probes | **$<1.5\text{ms}$ proxy latency** overhead | Lacks advanced mesh circuit-breaking. |
| **Vector + Loki Logging**| Low memory log indexing | Measured Loki RAM footprint | **~180 MB RAM** memory usage | Label-indexed log queries vs full-text. |
| **Hybrid CI Runner** | Zero-trust private network deploy | Workflow execution logs | **7m 45s** total pipeline execution | Local runner maintenance required. |
| **Dual-Tier DR Engine** | Survives hypervisor domain teardown | `scripts/restore-db.sh` execution | **Database table restoration validated** | Requires physical host volume mount. |

---

# CHAPTER 22: Maintenance, SRE Operations & Component Troubleshooting Runbooks

## 22.1 Component Diagnostic & Corrective Action Matrix

| Component | Symptom | Possible Cause | Diagnostic Command | Expected Output | Corrective Action | Verification Command |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Nomad** | Placement Failure (`No nodes eligible`) | Node memory/CPU limits exhausted | `nomad node status -self` | Resource limits near 100% | Scale down unused jobs or drain nodes | `nomad node status` |
| **Consul** | DNS resolution timeout | `systemd-resolved` interface binding error | `dig @127.0.0.1 -p 8600 postgres.service.consul` | `NOERROR` with IP | Restart `systemd-resolved` | `dig @127.0.0.1 -p 8600 ...` |
| **Vault** | API returns HTTP 503 Sealed | Node reboot or service restart | `vault status` | `Sealed: true` | Run `vault operator unseal` (3 shares) | `vault status \| grep Sealed` |
| **Traefik** | HTTP 503 Service Unavailable | Backend allocations down / failing checks | `curl -i http://192.168.10.30/api/health` | `HTTP/1.1 503` | Check Nomad task logs (`nomad alloc logs`) | `curl -i http://192.168.10.30/api/health` |
| **PostgreSQL**| Connection refused on 5432 | Allocation crashed or volume unmounted | `nomad job status postgres` | `running` | Restart job `nomad job restart postgres` | `pg_isready -h 192.168.10.21` |
| **Docker** | Container fails to boot | Storage driver or read-only volume error | `docker inspect <CONTAINER_ID>` | Error logs in JSON | Run `docker builder prune -a -f` | `docker ps` |

---

# CHAPTER 23: Performance Evaluation & Empirical Load Benchmarks

## 23.1 Measured Performance Data

> **Methodology Context**: Measurements were collected in the laboratory environment (`192.168.10.0/24`) across 10 execution runs under nominal load conditions. Nomad placement latency (~120ms) was observed during repeated deployments by analyzing evaluation creation to allocation issuance timestamps. Vault auth latency (~35ms) was observed during token authentication log timestamp analysis.

* **`GET /api/health` Total Latency**: **~6.6ms** (Time Name Lookup: `0.019ms`, Connect: `0.435ms`, Total: `6.59ms`).
* **`GET /api/tasks` Cache HIT (Redis)**: **1ms** Redis query latency, **~5.6ms** total HTTP latency.
* **`GET /api/tasks` Cache MISS (PostgreSQL)**: **16ms** DB query latency, **~21.0ms** total HTTP latency.
* **Nomad Evaluation Placement Latency**: **approximately 120ms** observed during repeated deployments.
* **Vault Workload Identity Authentication Latency**: **approximately 35ms** observed during token authentication log analysis.
* **Consul Local DNS Query Latency**: **<2ms** (`127.0.0.1:8600`).
* **DevSecOps Pipeline Duration**: **~7 minutes 45 seconds** total execution.

---

## 23.2 Empirical HTTP Throughput Load Benchmarks (ApacheBenchmark `ab`)
To evaluate platform throughput under concurrent client load, ApacheBenchmark (`ab`) tests were executed from the management bastion (`192.168.10.10`) targeting the edge ingress proxy (`http://192.168.10.30`):

### Load Test 1: `GET /api/health` (1,000 requests, Concurrency: 50)
```text
Concurrency Level:      50
Time taken for tests:   0.649 seconds
Complete requests:      1000
Failed requests:        0
Requests per second:    1540.56 [#/sec] (mean)
Time per request:       32.456 [ms] (mean)
Time per request:       0.649 [ms] (mean, across all concurrent requests)

Percentage of the requests served within a certain time (ms)
  50%     22 ms
  75%     34 ms
  90%     50 ms
  95%     66 ms
  99%    266 ms
 100%    537 ms (longest request)
```

### Load Test 2: `GET /api/tasks` Cache HIT (1,000 requests, Concurrency: 50)
```text
Concurrency Level:      50
Time taken for tests:   0.722 seconds
Complete requests:      1000
Failed requests:        0
Requests per second:    1385.91 [#/sec] (mean)
Time per request:       36.077 [ms] (mean)
Time per request:       0.722 [ms] (mean, across all concurrent requests)

Percentage of the requests served within a certain time (ms)
  50%     31 ms
  75%     42 ms
  90%     54 ms
  95%     69 ms
  99%    109 ms
 100%    141 ms (longest request)
```

---

# CHAPTER 24: Lessons Learned & Engineering Retrospective

## 24.1 Key Engineering Takeaways
1. **Nomad vs. Kubernetes Trade-off Realities**: Nomad dramatically reduces memory footprint (~450 MB control plane RAM), making it ideal for edge and private lab infrastructure. However, application packaging requires custom HCL job specs due to the lack of a Helm equivalent.
2. **Workload Identity Security Evolution**: Transitioning from static passwords to Nomad Workload Identity JWT tokens eliminated committed credentials in source code and ensured in-memory RAM disk secret rendering.
3. **Disaster Recovery Strategy**: Dual-tier storage (MinIO S3 + out-of-cluster Host PC storage) provided 100% database recovery capability following complete hypervisor domain teardowns.

---

# CHAPTER 25: Future Work & Platform Evolution Roadmap

Looking forward, the reference architecture can be expanded along several architectural dimensions:
1. **Multi-Datacenter Nomad & Consul Federation**: Connecting secondary datacenters (`dc2`) across geographic WAN networks to support multi-region failover.
2. **Automated Vault Key Unsealing**: Integrating HashiCorp Vault Cloud KMS or AWS KMS auto-unseal to eliminate manual Shamir key injection upon control node reboots.
3. **High-Availability Datastore Clustering**: Transitioning single-primary PostgreSQL to a Patroni HA cluster with pgBouncer connection pooling and dynamic failover.
4. **Edge Ingress VIP Failover**: Implementing Keepalived/VRRP across redundant edge proxy nodes (`edge1`, `edge2`) for high-availability ingress.
5. **OpenTelemetry & End-to-End Tracing**: Deploying OpenTelemetry collectors to trace REST API database and cache queries in Grafana Tempo.
6. **Full In-Mesh Mutual TLS (mTLS)**: Enforcing Consul Connect eBPF/Envoy sidecar proxies for end-to-end container traffic encryption.

---

# APPENDICES

## Appendix A: Master Repository File Tree Map
```text
/data/cloud-platform/
├── README.md
├── deploy.sh
├── .trivyignore
├── .github/
│   └── workflows/
│       └── devsecops-pipeline.yml
├── terraform/
│   ├── main.tf
│   ├── locals.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/vm/
├── ansible/
│   ├── site.yml
│   ├── deploy_applications.yml
│   ├── group_vars/all.yml
│   ├── inventory/hosts.ini
│   ├── jobs/
│   │   ├── applications/
│   │   │   ├── backend.nomad.hcl
│   │   │   └── frontend.nomad.hcl
│   │   └── infrastructure/
│   │       ├── postgres.nomad.hcl
│   │       ├── redis.nomad.hcl
│   │       ├── minio.nomad.hcl
│   │       ├── traefik.nomad.hcl
│   │       ├── prometheus.nomad.hcl
│   │       ├── loki.nomad.hcl
│   │       └── vector.nomad.hcl
│   └── roles/
├── apps/
│   ├── backend/
│   │   └── Dockerfile
│   └── frontend/
│       └── Dockerfile
├── libvirt/
│   └── networks/
├── cloud-init/
└── scripts/
    ├── deploy-platform.sh
    ├── validate-platform.sh
    ├── backup-db.sh
    └── restore-db.sh
```

---

## Appendix B: Comprehensive Network Port Matrix

| Port | Protocol | Service Name | Interface Scope | Purpose |
| :---: | :---: | :--- | :--- | :--- |
| `22` | TCP | OpenSSH | Management (`.10.x`) | Remote SSH Administration & Ansible Execution |
| `80` | TCP | Traefik | Edge Gateway (`.10.30`) | External HTTP Ingress VIP |
| `3000` | TCP | Grafana | Application (`.30.x`) | Web Telemetry & Monitoring Portal |
| `3100` | TCP | Loki | Cluster (`.20.x`) | Centralized Log Ingestion API |
| `4646` | TCP | Nomad HTTP | Cluster (`.20.x`) | Nomad Orchestration API & Web UI |
| `4647` | TCP | Nomad RPC | Cluster (`.20.x`) | Nomad Raft Server Communication |
| `5000` | TCP | Private Registry| Application (`.30.x`) | OCI Docker Image Storage |
| `5432` | TCP | PostgreSQL 16 | Application (`.30.x`) | Relational Database Engine |
| `6379` | TCP | Redis 7 | Application (`.30.x`) | Cache-Aside In-Memory Engine |
| `8200` | TCP | Vault HTTP | Cluster (`.20.x`) | Secrets Management API & JWT Auth |
| `8300` | TCP | Consul RPC | Cluster (`.20.x`) | Consul Raft Catalog Consensus |
| `8301` | TCP/UDP| Consul Serf | Cluster (`.20.x`) | Encrypted Serf LAN Gossip |
| `8500` | TCP | Consul HTTP | Cluster (`.20.x`) | Service Discovery Catalog API |
| `8600` | TCP/UDP| Consul DNS | Cluster (`.20.x`) | Internal DNS Resolution Engine |
| `9000` | TCP | MinIO S3 | Application (`.30.x`) | High-Speed Object Storage API |
| `9090` | TCP | Prometheus | Cluster (`.20.x`) | Time-Series Metrics Scraping Engine |
| `9100` | TCP | Node Exporter| Cluster (`.20.x`) | Host Hardware Telemetry Scrape |

---

## Appendix C: Firewall & Network Isolation Matrix

| Source Subnet | Destination Subnet | Allowed Ports | Purpose / Action |
| :--- | :--- | :--- | :--- |
| `192.168.10.0/24` (Management) | `192.168.20.0/24` (Cluster) | TCP 22, 4646, 8500, 8200 | ALLOW: Administrative access & CI deployment |
| `192.168.20.0/24` (Cluster) | `192.168.20.0/24` (Cluster) | TCP/UDP 4647, 8300, 8301, 8201 | ALLOW: Internal Raft consensus & Serf gossip |
| `192.168.30.0/24` (Application) | `192.168.30.0/24` (Application)| TCP 5432, 6379, 9000, 5000 | ALLOW: Microservice data communications |
| External / Internet | `192.168.10.30` (Edge Proxy) | TCP 80 | ALLOW: Public HTTP Web Traffic |
| External / Internet | `192.168.20.0/24` (Cluster) | ALL | DENY: Block external access to internal Raft/Serf |

---

## Appendix D: Engineering Glossary
* **Allocation (Alloc)**: A container instance or task assigned by Nomad's scheduler to a specific client compute node.
* **Evaluation (Eval)**: A Nomad state machine event representing a scheduling decision request.
* **JWKS**: JSON Web Key Set used by Vault to cryptographically verify Nomad Workload Identity tokens.
* **Serf Gossip**: SWIM protocol-based node membership and health tracking protocol encrypted via 32-byte AES-GCM keys.
* **SLSA**: Software Supply-chain Levels for Software Artifacts security standard.
* **VRL**: Vector Remap Language used to transform raw container log streams prior to Loki ingestion.

---

## Appendix E: Complete Subsystem Verification Commands Reference

### 1. HashiCorp Nomad Orchestration
```bash
export NOMAD_ADDR="http://192.168.10.11:4646"
nomad server members
nomad node status
nomad job status
nomad alloc status <ALLOC_ID>
nomad alloc logs <ALLOC_ID>
```

### 2. HashiCorp Consul Service Mesh
```bash
consul members
curl -s http://192.168.10.11:8500/v1/catalog/services
dig @192.168.10.11 -p 8600 postgres.service.consul SRV
consul keyring -list
```

### 3. HashiCorp Vault Secrets Engine
```bash
export VAULT_ADDR="http://192.168.10.11:8200"
vault status
vault kv get secret/postgres
vault auth list
```

### 4. Traefik Ingress Proxy
```bash
curl -i http://192.168.10.30:8080/ping
curl -i http://192.168.10.30/api/health
```

### 5. Docker Runtime & Registry
```bash
docker ps
docker inspect <CONTAINER_ID> | jq .[0].HostConfig.CapDrop
curl -s http://192.168.10.21:5000/v2/_catalog
```

### 6. Observability Stack (Prometheus, Loki, Vector)
```bash
curl -s http://192.168.10.21:9090/-/healthy
curl -s http://192.168.10.21:3100/ready
curl -s 'http://192.168.10.21:3100/loki/api/v1/query?query=%7Bservice%3D~%22backend.*%22%7D' | jq .
```

### 7. Disaster Recovery & Platform Validation
```bash
./scripts/backup-db.sh
./scripts/restore-db.sh
./scripts/validate-platform.sh
```

---

## Appendix F: Master Architecture Decision Records Summary
* **ADR-001**: Adopted Nomad for ~85% reduction in control plane memory overhead compared to Kubernetes.
* **ADR-002**: Adopted Vault JWT Workload Identity to eliminate static database credentials on disk.
* **ADR-003**: Adopted Traefik for dynamic Consul catalog route discovery without proxy reloads.
* **ADR-004**: Adopted Vector + Loki for lightweight label-indexed container logging.
* **ADR-005**: Adopted Hybrid Cloud & Self-Hosted runner architecture for security and private network access.
* **ADR-006**: Adopted Dual-Tier DR strategy to guarantee database recovery after hypervisor teardowns.
* **ADR-007**: Adopted Immutable Git Commit SHA image tagging for supply chain traceability.
* **ADR-008**: Adopted Sigstore Cosign for cryptographic container image attestation on private registry.

---

## Appendix G: Troubleshooting Cheat Sheet
* **Symptom**: `Nomad placement failure` $\rightarrow$ Run `nomad node status -self` to check RAM/CPU limits.
* **Symptom**: `Vault HTTP 503 Sealed` $\rightarrow$ Run `vault operator unseal` with 3 Shamir key shares.
* **Symptom**: `Traefik HTTP 503` $\rightarrow$ Run `nomad job status backend-api` to inspect container health checks.
* **Symptom**: `Consul DNS timeout` $\rightarrow$ Run `systemctl restart systemd-resolved` on worker host.

---

## Appendix H: Performance Measurement Data Summary

| Metric Description | Measured Baseline Value | Measurement Method / Context |
| :--- | :---: | :--- |
| **Control Plane Memory Consumption** | ~450 MB RAM | Observed laboratory RSS value measured via `ps aux` & `systemd-cgtop`. |
| **`GET /api/health` HTTP Throughput** | 1,540.56 req/sec | Measured via ApacheBenchmark (`ab -n 1000 -c 50`). |
| **`GET /api/health` 95th Latency** | 66 ms | Measured 95th percentile under 50 concurrent client load. |
| **`GET /api/tasks` Cache HIT Throughput** | 1,385.91 req/sec | Measured via ApacheBenchmark (`ab -n 1000 -c 50`). |
| **Nomad Placement Scheduling Latency** | ~120 ms | Observed during repeated deployments via evaluation timestamps. |
| **Vault Workload Identity Auth Latency** | ~35 ms | Observed during token authentication log timestamp analysis. |
| **Consul DNS Query Latency** | <2 ms | Measured via `dig` against local agent (`127.0.0.1:8600`). |
| **DevSecOps Pipeline Duration** | ~7 minutes 45 seconds | Measured total run across all 8 CI/CD phases. |

---

## Appendix I: Platform Operations & Audit Verification Checklist
- [x] Libvirt virtual networks (`management`, `cluster`, `application`) active.
- [x] All 7 QEMU/KVM virtual machines reachable via SSH Ed25519 key authentication.
- [x] Linux kernel sysctl hardening applied (`ip_forward=0`, `tcp_syncookies=1`, `aslr=2`).
- [x] 3-Node HashiCorp Nomad Raft consensus ring active (`:4646`).
- [x] 3-Node HashiCorp Consul Raft consensus ring active (`:8300`) with AES-GCM gossip encryption (`:8301`).
- [x] HashiCorp Vault cluster unsealed and JWT Auth Backend configured (`:8200`).
- [x] Traefik edge proxy routing HTTP requests (`:80`) dynamically via Consul catalog integration.
- [x] PostgreSQL 16 database and Redis 7 cache running with dynamic secret injection into RAM disk (`tmpfs`).
- [x] Vector logging daemon streaming container logs to Grafana Loki (`:3100`).
- [x] Automated 24-hour database backup batch job (`postgres-backup.nomad.hcl`) backing up to MinIO S3 and Host PC storage.
- [x] 8-Phase DevSecOps pipeline (`devsecops-pipeline.yml`) incorporating SLSA-inspired supply chain practices.
- [x] `./scripts/validate-platform.sh` returning zero exit failures across all cluster validation tasks.

---
*End of Production-Oriented Reference Architecture & SRE Operational Handbook.*
