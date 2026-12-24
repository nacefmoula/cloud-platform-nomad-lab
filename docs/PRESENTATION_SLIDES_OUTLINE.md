# Oral Defense Presentation Deck Outline
## HashiCorp Nomad Light-Weight Cloud Orchestration Platform vs. Kubernetes

**Presenter**: Engineering Intern  
**Project Track**: Cloud & Cybersecurity  
**Technologies**: HashiCorp Nomad, Consul, Vault, Traefik, PostgreSQL, Redis, Next.js, NestJS  

---

### Slide 1: Title & Introduction
- **Title**: Lightweight Container Cloud Platform Alternative to Kubernetes
- **Subtitle**: Production-Inspired Orchestration, Service Mesh & Secrets Management with HashiCorp Stack
- **Presenter**: Engineering Intern
- **Key Message**: Demonstrating how HashiCorp Nomad, Consul, and Vault deliver enterprise-grade cloud orchestration with 85% lower system overhead than Kubernetes.

---

### Slide 2: Context & Problem Statement
- **The Kubernetes Challenge in Mid-Sized Organizations**:
  - High operational complexity (etcd cluster, complex CNI plugins, ingress controllers, CRD proliferation).
  - Heavy resource footprint (~4 GB RAM control plane overhead before running workload applications).
  - Steep learning curve for developers and SRE teams.
- **Project Goal**:
  - Design, deploy, and operate a production-ready, lightweight alternative platform built on HashiCorp Nomad, Consul, Vault, and Traefik.

---

### Slide 3: Key Technology Stack & Architecture
- **HashiCorp Nomad 1.10.2**: Workload scheduling and allocation lifecycle manager (Docker & native binaries).
- **HashiCorp Consul 1.20.2**: Service discovery, health monitoring, and dynamic DNS routing.
- **HashiCorp Vault 1.20.2**: Centralized secrets engine & Vault JWT Workload Identity provider.
- **Traefik v3.3.4**: Dynamic edge ingress proxy integrated with Consul Catalog.

---

### Slide 4: Multi-Node Cluster Topology
- **Infrastructure Layout**:
  - `management` (`192.168.10.10`): Bastion host, Ansible/Terraform automation node, Git runner.
  - `node1-3` (`192.168.10.11-13`): 3-Node HashiCorp Control Plane running Raft consensus (Nomad, Consul, Vault).
  - `client1-2` (`192.168.10.21-22`): Worker nodes running container workloads and Docker Registry.
  - `edge` (`192.168.10.30`): Ingress routing node executing Traefik reverse proxy.

---

### Slide 5: Nomad vs. Kubernetes — Quantitative Benchmark
- **Resource Efficiency Matrix**:

| Feature / Metric | Kubernetes Ecosystem (K8s + Istio + Vault) | HashiCorp Stack (Our Implementation) |
| :--- | :--- | :--- |
| **Control Plane RAM** | ~3,500 MB – 5,000 MB | **~450 MB** (85% reduction) |
| **Binary Deployment** | Multiple micro-services & CRDs | **Single static Go binary** per tool |
| **Bootstrap Time** | 15 – 30 Minutes | **< 4 Minutes** via `./deploy.sh` |
| **Workload Support** | Containers (and VMs via KubeVirt) | Native Containers, Exec, Java, QEMU |

---

### Slide 6: Zero-Trust Security & Vault Workload Identity
- **Secrets Management Workflow**:
  1. Nomad job tasks authenticate to Vault using **Vault JWT Auth Method** with Nomad workload tokens.
  2. Vault validates token signatures against Nomad’s public JWKS endpoint (`http://192.168.10.11:4646/.well-known/jwks.json`).
  3. Nomad renders secrets directly into in-memory `/secrets/file.env` environment files without writing unencrypted secrets to disk.
  4. **Zero Hardcoded Secrets**: Source code strictly uses `configService.getOrThrow()`.

---

### Slide 7: Dynamic Service Discovery & Ingress Routing
- **Traefik + Consul Catalog Integration**:
  - Microservices register with Consul tags (e.g., `traefik.http.routers.backend-api.rule=PathPrefix(/api)`).
  - Traefik automatically discovers route endpoints and dynamic worker node ports without manual ingress rules.
  - Health probes (`/api/health`) automatically remove unhealthy container instances from active load balancer pools.

---

### Slide 8: Datastore & Microservices Application Layer
- **PostgreSQL 16 Stateful Workload**: TypeORM persistence engine for task entities.
- **Redis 7 Cache Engine**: In-memory Cache-Aside engine delivering sub-2ms read response times.
- **NestJS Backend**: High-performance REST API returning `X-Cache: HIT` / `MISS` response headers.
- **Next.js 14 Frontend**: Interactive Glassmorphism UI rendering live latency metrics and task CRUD controls.

---

### Slide 9: Live Demo & Performance Evidence
- **Live Demo Steps**:
  1. Access Next.js UI at `http://192.168.10.30/`.
  2. Create a new task via `POST /api/tasks`.
  3. Query tasks: First query hits PostgreSQL DB (`MISS`, ~13ms), second query hits Redis Cache (`HIT`, sub-2ms).
  4. Perform status update (`PATCH`) and observe automatic Redis cache invalidation.

---

### Slide 10: High Availability & Rolling Updates
- **Declarative Job Updates**:
  ```hcl
  update {
    max_parallel     = 1
    min_healthy_time = "10s"
    healthy_deadline = "5m"
    auto_revert      = true
  }
  ```
- Zero-downtime rolling updates update one allocation at a time. If health checks fail, Nomad automatically triggers an instant rollback (`auto_revert = true`).

---

### Slide 11: End-to-End Automation & CI/CD Pipeline
- **One-Command Master Deployment (`./deploy.sh`)**:
  - **Phase 1**: Local repository sync & SSH key configuration.
  - **Phase 2**: Ansible infrastructure bootstrap (Nomad, Consul, Vault).
  - **Phase 3**: Core datastores & observability job deployment.
  - **Phase 4**: Microservices Docker build, local registry push & Nomad submission.
  - **Phase 5**: Cluster health verification probes.

---

### Slide 12: Observability & Monitoring Stack
- **Prometheus**: Aggregates node metrics (`node-exporter`), Nomad allocation metrics, and Traefik ingress telemetry.
- **Grafana**: Auto-provisioned dashboards accessible at `http://192.168.10.30/grafana/`.
- Pre-configured dashboards for Node CPU/RAM, Traefik HTTP Request Rates, PostgreSQL query performance, and Redis memory hit ratios.

---

### Slide 13: Technical Difficulties Encountered & Solutions
- **Difficulty 1: Docker Container DNS & Dynamic Ports**
  - *Challenge*: Containers could not resolve `redis.service.consul` because Nomad assigns dynamic host ports.
  - *Solution*: Used Nomad Consul Service Discovery templating (`{{ range service "redis" }}{{ .Address }}:{{ .Port }}{{ end }}`) to inject exact IP and port dynamically.
- **Difficulty 2: Non-Interactive CLI Automation**
  - *Challenge*: `nomad job restart` defaulted to interactive prompt `-on-error=ask`.
  - *Solution*: Added `-yes -on-error=fail` flags in Ansible playbooks.

---

### Slide 14: Personal Learning & Key Takeaways
- Mastery of HashiCorp cloud infrastructure ecosystem (Nomad, Consul, Vault).
- Practical implementation of Zero-Trust security and dynamic ingress load balancing.
- Hands-on experience building enterprise IaC pipelines with Terraform, Ansible, and Docker.
- Ability to evaluate and justify cloud architectural trade-offs objectively.

---

### Slide 15: Conclusion & Q&A
- **Summary**: Delivered a fully automated, operational, production-inspired cloud container platform proving that HashiCorp Nomad is an efficient, robust alternative to Kubernetes.
- **Repository**: `https://github.com/nacefmoula/cloud-platform-nomad-lab`
- **Questions & Answers**: Thank you for your attention. Open for jury questions!
