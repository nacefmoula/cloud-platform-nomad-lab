# 📖 Site Reliability Engineering (SRE) Operational Runbook & Day-2 Playbook

**Platform Scope**: HashiCorp Nomad, Consul, Vault, Traefik, PostgreSQL, Redis, MinIO, Prometheus, Grafana  
**Target Audience**: Site Reliability Engineers, DevOps Engineers, System Administrators  
**Operational Status**: Active Operations Guide

---

## 📋 Table of Contents
1. [Day-2 Cluster Operations & Health Verification](#1-day-2-cluster-operations--health-verification)
2. [Secret Management & Zero-Downtime Credential Rotation](#2-secret-management--zero-downtime-credential-rotation)
3. [Horizontal Workload Scaling & Placement Engineering](#3-horizontal-workload-scaling--placement-engineering)
4. [Node Replacement, Cluster Expansion & Maintenance Drains](#4-node-replacement-cluster-expansion--maintenance-drains)
5. [Rolling Upgrades for HashiCorp Control Plane Services](#5-rolling-upgrades-for-hashicorp-control-plane-services)
6. [Gossip Key & Cryptographic Secret Rotation](#6-gossip-key--cryptographic-secret-rotation)
7. [HashiCorp Control Plane Snapshot Management (Nomad, Consul, Vault)](#7-hashicorp-control-plane-snapshot-management-nomad-consul-vault)
8. [Dual-Tier Disaster Recovery & Database Restoration Engine](#8-dual-tier-disaster-recovery--database-restoration-engine)
9. [Registry Storage Maintenance & Garbage Collection](#9-registry-storage-maintenance--garbage-collection)
10. [Log Aggregation, Telemetry Scrape & Observability Operations](#10-log-aggregation-telemetry-scrape--observability-operations)
11. [Emergency Incident Response & Troubleshooting Matrix](#11-emergency-incident-response--troubleshooting-matrix)

---

## 1. Day-2 Cluster Operations & Health Verification

### 1.1 Verifying Control Plane Consensus
To verify that HashiCorp control plane services (Nomad, Consul, Vault) have achieved active Raft quorum across `node1`, `node2`, and `node3`:

```bash
# 1. Inspect Nomad Server Cluster Status & Raft Leader
export NOMAD_ADDR="http://192.168.10.11:4646"
nomad server members
nomad operator raft list-peers

# 2. Inspect Consul Cluster Status & Raft Members
curl -s http://192.168.10.11:8500/v1/operator/raft/configuration | jq '.Servers[] | {Node: .Node, Address: .Address, Leader: .Leader}'

# 3. Inspect Vault Seal State across Control Nodes
export VAULT_ADDR="http://192.168.10.11:8200"
vault status
```

---

## 2. Secret Management & Zero-Downtime Credential Rotation

### 2.1 Rotating PostgreSQL Database Credentials Without Downtime
To rotate PostgreSQL database passwords without interrupting application traffic:

```bash
# Step 1: Update user password inside PostgreSQL container
ssh ubuntu@192.168.10.10 "
  export NOMAD_ADDR=http://192.168.10.11:4646
  POSTGRES_ALLOC=\$(nomad job status postgres | grep running | awk '{print \$1}' | head -n1)
  nomad alloc exec \$POSTGRES_ALLOC psql -U postgres -c \"ALTER USER postgres WITH PASSWORD 'NewSecurePass2026!';\"
"

# Step 2: Write updated secret to Vault KV v2 secret store
ssh ubuntu@192.168.10.10 "
  BOOTSTRAP_TOKEN=\$(ssh ubuntu@192.168.10.11 'sudo jq -r .root_token /opt/vault/bootstrap/bootstrap.json')
  VAULT_ADDR=http://192.168.10.11:8200 VAULT_TOKEN=\$BOOTSTRAP_TOKEN vault kv put secret/postgres username=postgres password='NewSecurePass2026!' database=cloud_platform_db
"

# Step 3: Trigger Nomad rolling restart to fetch new secrets via JWT & Vault
ssh ubuntu@192.168.10.10 "
  export NOMAD_ADDR=http://192.168.10.11:4646
  nomad job restart -yes -on-error=fail backend-api
"
```

---

## 3. Horizontal Workload Scaling & Placement Engineering

### 3.1 Scaling Backend & Frontend Allocations
To scale microservice allocations across worker compute nodes (`client1`, `client2`):

```bash
# Scale NestJS API microservice to 4 allocations
export NOMAD_ADDR="http://192.168.10.11:4646"
nomad job scale backend-api api 4

# Scale Next.js Frontend microservice to 4 allocations
nomad job scale frontend-ui web 4

# Verify distribution of allocations across worker nodes
nomad job status backend-api | grep running
```

---

## 4. Node Replacement, Cluster Expansion & Maintenance Drains

### 4.1 Draining a Worker Node for Maintenance
To gracefully drain allocations off a worker node (e.g. `client2`) before performing kernel updates or VM maintenance:

```bash
export NOMAD_ADDR="http://192.168.10.11:4646"

# 1. Identify Node ID
CLIENT2_ID=$(nomad node status | grep client2 | awk '{print $1}')

# 2. Enable node drain (Nomad reschedules task allocations onto client1)
nomad node drain -enable -yes -deadline 5m $CLIENT2_ID

# 3. Monitor allocation relocation status
nomad node status $CLIENT2_ID

# 4. Re-enable node after maintenance completion
nomad node drain -disable $CLIENT2_ID
```

### 4.2 Adding a New Worker Node (`client3`) to the Cluster
1. **Provision Node**: Spin up new Ubuntu Server 24.04 VM (`client3` at `192.168.10.23`).
2. **Update Inventory**: Add `client3` under `[nomad_clients]` in `ansible/inventory/hosts.ini`.
3. **Execute Ansible Role**:
   ```bash
   ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/site.yml --limit client3
   ```
4. **Verify Registration**: Confirm node registration in Nomad (`nomad node status`) and Consul (`consul members`).

---

## 5. Rolling Upgrades for HashiCorp Control Plane Services

### 5.1 Upgrading Nomad / Consul Server Nodes (`node1-3`)
When performing binary version upgrades on control plane nodes:
1. **Upgrade Follower Node First (`node3`)**: Stop service, update binary, restart service. Verify Raft cluster membership (`consul operator raft list-peers` / `nomad operator raft list-peers`).
2. **Upgrade Follower Node Second (`node2`)**: Repeat process and verify Raft quorum ($2/3$ nodes healthy).
3. **Step Down Leader (`node1`)**:
   ```bash
   # Step down Consul leader gracefully
   consul operator raft step-down
   ```
4. **Upgrade Former Leader Node (`node1`)**: Update binary, restart service, and confirm healthy cluster state.

---

## 6. Gossip Key & Cryptographic Secret Rotation

### 6.1 Rotating Consul Serf Gossip Key Across Cluster
To rotate Consul Serf gossip encryption keys without downtime:

```bash
# 1. Generate new 32-byte Base64 key
NEW_KEY=$(consul keygen)

# 2. Install new key across all Consul agents
consul keyring -install=$NEW_KEY

# 3. Use new key for encryption
consul keyring -use=$NEW_KEY

# 4. Remove old key from keyring
consul keyring -remove=<OLD_KEY>
```

---

## 7. HashiCorp Control Plane Snapshot Management (Nomad, Consul, Vault)

### 7.1 On-Demand Snapshot Creation
```bash
# 1. Backup Nomad Cluster State Snapshot
export NOMAD_ADDR="http://192.168.10.11:4646"
nomad operator snapshot save /data/cloud-platform/backups/nomad-snapshot-$(date +%Y%m%d%H%M).snap

# 2. Backup Consul Service Mesh Catalog Snapshot
consul snapshot save /data/cloud-platform/backups/consul-snapshot-$(date +%Y%m%d%H%M).snap

# 3. Backup Vault Raft Storage Snapshot
export VAULT_ADDR="http://192.168.10.11:8200"
export VAULT_TOKEN=$(ssh ubuntu@192.168.10.11 'sudo jq -r .root_token /opt/vault/bootstrap/bootstrap.json')
vault operator raft snapshot save /data/cloud-platform/backups/vault-snapshot-$(date +%Y%m%d%H%M).snap
```

---

## 8. Dual-Tier Disaster Recovery & Database Restoration Engine

### 8.1 Executing Automated Database Backups
To stream a compressed SQL dump of PostgreSQL to both MinIO S3 object storage (`s3://postgres-backups/`) and Host PC storage (`/data/cloud-platform/backups/postgres/`):

```bash
# Execute from Host PC repository root:
./scripts/backup-db.sh
```

### 8.2 Restoring Cluster Database State & Flushing Cache
To restore the latest database dump into a newly deployed or recovered cluster:

```bash
# Execute from Host PC repository root:
./scripts/restore-db.sh
```

---

## 9. Registry Storage Maintenance & Garbage Collection

### 9.1 Executing Private Docker Registry Garbage Collection
Over time, pushed Docker image tags consume disk space on `client1`. To purge untagged image blobs:

```bash
# 1. Connect to client1 worker node
ssh ubuntu@192.168.10.21 "
  REGISTRY_ALLOC=\$(NOMAD_ADDR=http://192.168.10.11:4646 nomad job status registry | grep running | awk '{print \$1}' | head -n1)
  NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec \$REGISTRY_ALLOC bin/registry garbage-collect /etc/docker/registry/config.yml
"
```

---

## 10. Log Aggregation, Telemetry Scrape & Observability Operations

### 10.1 Inspecting Nomad Task Allocation Logs
```bash
export NOMAD_ADDR="http://192.168.10.11:4646"

# Fetch allocation ID for backend-api
ALLOC_ID=$(nomad job status backend-api | grep running | awk '{print $1}' | head -n1)

# Stream stdout container logs
nomad alloc logs -tail $ALLOC_ID server

# Stream stderr container logs
nomad alloc logs -stderr -tail $ALLOC_ID server
```

---

## 11. Emergency Incident Response & Troubleshooting Matrix

| Incident Symptom | Root Cause Analysis | Corrective Action |
| :--- | :--- | :--- |
| **HTTP 503 Service Unavailable on Traefik** | Service containers down or Consul health check failing | Check Nomad allocation status (`nomad status backend-api`). Verify container liveness logs (`nomad alloc logs <alloc_id>`). |
| **Vault API 503 Sealed Error** | Vault service restarted or unseal key loss | Run `vault operator unseal` using Shamir key shares stored in `/opt/vault/bootstrap/bootstrap.json`. |
| **Nomad Placement Failure (No Nodes Eligible)** | Insufficient RAM/CPU on worker nodes | Check node capacity (`nomad node status -self`). Scale down unused jobs or add additional worker nodes (`client3`). |
| **Consul DNS Resolution Timeout** | `systemd-resolved` DNS loopback binding failed | Verify systemd-resolved status on client host: `systemctl status systemd-resolved`. Check DNS query: `dig @127.0.0.1 -p 8600 postgres.service.consul`. |
