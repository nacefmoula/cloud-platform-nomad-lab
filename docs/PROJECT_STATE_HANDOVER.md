# 🚀 Project State & Architecture Handover Document

**Project Name**: Cloud Platform (Nomad / Consul / Vault / Traefik Infrastructure Lab)  
**Repository**: `/data/cloud-platform`  
**Remote Git**: `https://github.com/nacefmoula/cloud-platform-nomad-lab.git` (Branch: `main`)  
**Document Generated**: July 24, 2026  

---

## 📌 Executive Summary

This repository contains a full **Infrastructure-as-Code (IaC)** implementation for a private cloud platform running on a Linux host via QEMU/KVM/Libvirt. 

The platform provisions virtual machines with Terraform, configures base operating systems with Cloud-Init, orchestrates services with Ansible, and runs a high-availability **HashiCorp stack** (Consul, Nomad, Vault) integrated with **Traefik v3** as an ingress proxy and **Docker** as a container runtime.

---

## 🏗️ Architecture & Network Topology

### 1. Virtual Networks (`libvirt/networks/`)
- **Management Network** (`192.168.10.0/24` on `virbr1`): SSH, Ansible control node, binary artifact cache.
- **Cluster Network** (`192.168.20.0/24` on `virbr2`): HashiCorp internal communication (Consul gossip, Raft consensus, Nomad RPC, Vault API).
- **Application Network** (`192.168.30.0/24` on `virbr3`): Ingress routing and inter-container workload traffic.

### 2. Node Allocation (`terraform/locals.tf` & `ansible/inventory/hosts.yml`)
- `management` (`192.168.10.10` / `192.168.20.10`): Ansible control node & HashiCorp binary artifact cache (`/opt/artifacts`).
- `node1` (`192.168.10.11` / `192.168.20.11`): Primary HA Control Plane node (Consul Server leader, Nomad Server leader, Vault Server leader).
- `node2` (`192.168.10.12` / `192.168.20.12`): HA Control Plane node 2.
- `node3` (`192.168.10.13` / `192.168.20.13`): HA Control Plane node 3.
- `client1` (`192.168.10.21` / `.20.21` / `.30.21`): Nomad worker node 1 + Docker daemon.
- `client2` (`192.168.10.22` / `.20.22` / `.30.22`): Nomad worker node 2 + Docker daemon.
- `edge` (`192.168.10.30` / `.20.30` / `.30.30`): Ingress node running Traefik proxy as a Nomad job.

---

## 🔄 How the Infrastructure Works

1. **Provisioning (`scripts/deploy.sh`)**:
   - `terraform apply` provisions 7 QEMU/KVM VMs using Cloud-Init network and user templates.
   - `bootstrap-management.sh` installs Ansible/Git/Python on `management`, downloads HashiCorp zips to `/opt/artifacts/`, and rsyncs the `ansible/` project folder.
2. **Cluster Deployment (`ansible/playbooks/site.yml`)**:
   - **`bootstrap.yml`**: Configures base OS, systemd limits, SSH, and packages via role `common`.
   - **`consul.yml`**: Configures 3 Consul servers + 3 Consul clients with Raft auto-join.
   - **`docker.yml`**: Installs Docker engine on worker and edge nodes.
   - **`nomad.yml`**: Sets up 3 Nomad servers + 3 Nomad client agents.
   - **`vault.yml`**: Installs Vault, initializes Raft storage, unseals cluster, enables KV engine, mounts Vault JWT auth engine (`jwt-nomad`), and configures ACL policies and roles (`nomad-workloads`).
   - **`cli.yml`**: Deploys CLI tools to management node.
   - **`traefik.yml`**: Submits Traefik ingress job to Nomad.
3. **Workload Identity (JWT)**:
   - Nomad acts as a JWT/OIDC issuer exposing JWKS (`http://192.168.20.11:4646/.well-known/jwks.json`).
   - Tasks requesting Vault tokens present JWTs to Vault, which validates claims and injects Vault tokens into `/secrets/vault.token`.
4. **Edge Routing**:
   - Traefik container running on `edge` queries Nomad API at `http://{{ env "attr.unique.network.ip-address" }}:4646` (host IP `192.168.20.30:4646`).
   - Traefik automatically discovers tasks registered in Nomad/Consul and routes incoming HTTP traffic on ports `80`/`443`/`8080`.

---

## 🛠️ Summary of Fixes Completed Today

| Issue | Root Cause | Fix Applied |
| :--- | :--- | :--- |
| **Nomad Jinja Template Crash** | `nomad.hcl.j2` attempted `{% include 'vault-block.hcl.j2' %}` which did not exist. | Cleaned up `nomad.hcl.j2` with native Vault Workload Identity block. |
| **Playbook Host Truncation** | `vault/tasks/unseal.yml` and `bootstrap-login.yml` used `meta: end_host`. | Replaced `meta: end_host` with task-level `when: inventory_hostname == groups['nomad_servers'][0]` conditionals. |
| **Traefik `connection refused`** | Traefik container tried connecting to `127.0.0.1:4646` inside isolated container netns. | Updated endpoint to `http://{{ env "attr.unique.network.ip-address" }}:4646` so container reaches host agent at `192.168.20.30:4646`. |
| **Jinja2 Syntax Parsing Error** | Ansible attempted to parse `{{ env "attr..." }}` as Jinja2 expression during template rendering. | Escaped Jinja delimiters in `traefik_provider_nomad_endpoint`: `'http://{{ "{" }}{{ "{" }} env "attr.unique.network.ip-address" {{ "}" }}{{ "}" }}:4646'`. |
| **Undefined `nomad_vault_address`** | `ansible.cfg` uses `inventory/hosts.yml`, so Ansible ignored `ansible/group_vars/all.yml`. | Added `nomad_vault_address` and Vault JWT variables to `ansible/inventory/group_vars/all.yml`. |
| **Empty Task File Warnings** | `bootstrap-env.yml`, `bootstrap-cleanup.yml`, `bootstrap-validation.yml` were 0-byte files. | Added explicit debug tasks to ensure clean parsing with zero syntax warnings. |

All changes committed and pushed to `main` branch (`origin/main`).

---

## 🎯 Agreed Design Specifications (from `/grill-me` Session)

During our alignment interview, we finalized the design for the upcoming **Core Infrastructure Jobs Phase**:

1. **Data Layer (PostgreSQL & Redis)**:
   - Credentials seeded in Vault KV (`secret/data/postgres`, `secret/data/redis`).
   - Retrieved by Nomad tasks at container startup using Vault JWT Workload Identity.
   - Data stored persistently on worker nodes via Nomad `host_volume` mounts (`/var/lib/nomad/volumes/postgres` and `/var/lib/nomad/volumes/redis`).
2. **Observability Stack (Prometheus & Grafana)**:
   - Prometheus configured with Consul Service Discovery (`consul_sd_configs`) to automatically discover Nomad clients, Consul agents, Traefik, and microservices.
   - Grafana exposed via Traefik (`grafana.service.consul`) with pre-configured Prometheus datasource.
3. **Private Container Registry**:
   - Local Docker Registry v2 service running as a Nomad job with persistent host volume storage (`/var/lib/nomad/volumes/registry`) and Consul service registration (`registry.service.consul:5000`).
4. **Deployment Automation**:
   - Create `ansible/playbooks/infrastructure_jobs.yml` to automate Vault KV secret seeding, host volume directory creation on worker nodes, and submission of all 5 infrastructure HCL jobs to Nomad.

---

## 📋 Immediate Next Steps for Tomorrow's Session

When starting the next session, instruct the AI assistant with:

> *"Load `docs/PROJECT_STATE_HANDOVER.md` and start implementing `ansible/playbooks/infrastructure_jobs.yml` along with the 5 infrastructure Nomad job specifications (`postgres.nomad.hcl`, `redis.nomad.hcl`, `registry.nomad.hcl`, `prometheus.nomad.hcl`, `grafana.nomad.hcl`)."*

---
