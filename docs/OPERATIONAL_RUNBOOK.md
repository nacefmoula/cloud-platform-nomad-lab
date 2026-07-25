# SRE Operational Runbook & Day-2 Playbook
## HashiCorp Nomad, Consul & Vault Cloud Platform

---

### Section 1: Secret Management & Password Rotation

#### 1.1 Vault Key-Value Secret Engine Structure
All application credentials are stored in Vault's KV Version 2 secret engine at `secret/data/postgres` and `secret/data/redis`.

#### 1.2 Rotating PostgreSQL Database Credentials
To rotate the PostgreSQL database password without application downtime:

```bash
# 1. Update password in PostgreSQL container
ssh ubuntu@192.168.10.10 "
  NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec \$(nomad job status postgres | grep running | awk '{print \$1}') psql -U postgres -c \"ALTER USER postgres WITH PASSWORD 'NewSecurePass2026!';\"
"

# 2. Write updated secret to Vault
ssh ubuntu@192.168.10.10 "
  VAULT_TOKEN=\$(ssh ubuntu@192.168.10.11 'sudo jq -r .root_token /opt/vault/bootstrap/bootstrap.json')
  VAULT_ADDR=http://192.168.10.11:8200 VAULT_TOKEN=\$VAULT_TOKEN vault kv put secret/postgres username=postgres password='NewSecurePass2026!' database=cloud_platform_db
"

# 3. Trigger Nomad job template re-rendering & rolling update
ssh ubuntu@192.168.10.10 "
  NOMAD_ADDR=http://192.168.10.11:4646 nomad job restart -yes -on-error=fail backend-api
"
```

---

### Section 2: Horizontal Scaling & Workload Management

#### 2.1 Scaling Up Backend Allocations
To scale the NestJS API microservice from 2 to 4 instances:

```bash
ssh ubuntu@192.168.10.10 "
  NOMAD_ADDR=http://192.168.10.11:4646 nomad job scale backend-api api 4
"
```

#### 2.2 Verifying Scaling in Nomad & Consul
```bash
# Check Nomad allocation status
ssh ubuntu@192.168.10.10 "NOMAD_ADDR=http://192.168.10.11:4646 nomad status backend-api"

# Query Consul service instances registered with Traefik
ssh ubuntu@192.168.10.10 "curl -s http://192.168.10.11:8500/v1/catalog/service/backend-api | jq '.[].ServicePort'"
```

---

### Section 3: Zero-Downtime Deployment & Automatic Rollback

#### 3.1 Triggering a Deployment Rollback
If a bad job version is deployed, revert to the previous known healthy version immediately:

```bash
# View job version history
ssh ubuntu@192.168.10.10 "NOMAD_ADDR=http://192.168.10.11:4646 nomad job history backend-api"

# Revert to version 3
ssh ubuntu@192.168.10.10 "NOMAD_ADDR=http://192.168.10.11:4646 nomad job revert backend-api 3"
```

---

### Section 4: Node Failure Simulation & Auto-Rescheduling

#### 4.1 Simulating Worker Node Outage
To test Nomad's automatic rescheduling capability during a node crash:

```bash
# Drain worker node client2 to simulate hardware failure
ssh ubuntu@192.168.10.10 "
  CLIENT2_ID=\$(NOMAD_ADDR=http://192.168.10.11:4646 nomad node status | grep client2 | awk '{print \$1}')
  NOMAD_ADDR=http://192.168.10.11:4646 nomad node drain -enable -yes \$CLIENT2_ID
"

# Observe allocations automatically moving to client1 node
ssh ubuntu@192.168.10.10 "NOMAD_ADDR=http://192.168.10.11:4646 nomad status backend-api"

# Reactivate worker node client2
ssh ubuntu@192.168.10.10 "
  NOMAD_ADDR=http://192.168.10.11:4646 nomad node drain -disable \$CLIENT2_ID
"
```

---

### Section 5: Backup & Disaster Recovery

#### 5.1 Backing Up Nomad State & Vault Secrets
```bash
# Export Consul KV and Catalog state
ssh ubuntu@192.168.10.10 "curl -s http://192.168.10.11:8500/v1/kv/?recurse=true > /home/ubuntu/consul_kv_backup.json"

# Backup Vault bootstrap keys & secrets
ssh ubuntu@192.168.10.11 "sudo cat /opt/vault/bootstrap/bootstrap.json > /home/ubuntu/vault_bootstrap_backup.json"
```

#### 5.2 Triggering On-Demand Dual-Tier Database Backups
To manually trigger a compressed snapshot of PostgreSQL streamed to both MinIO S3 (`s3://postgres-backups/`) and Host PC storage (`/data/cloud-platform/backups/postgres/`):

```bash
# Execute from Host PC repository root:
./scripts/backup-db.sh
```

#### 5.3 Triggering Manual Database Restoration
To restore the latest database snapshot into a running cluster and flush Redis cache:

```bash
# Execute from Host PC repository root:
./scripts/restore-db.sh
```

#### 5.4 Inspecting MinIO S3 Buckets via MinIO Client (`mc`)
```bash
ssh ubuntu@192.168.10.10 "
  /tmp/mc alias set localminio http://192.168.10.21:9000 minioadmin MinIOClusterSecure2026!
  /tmp/mc ls localminio/postgres-backups/
"
```
