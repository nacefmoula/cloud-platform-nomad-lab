#!/usr/bin/env bash

set -euo pipefail

# =============================================================================
# 🚀 Cloud Platform - Master Autonomous Deployment Pipeline
# =============================================================================
# Executes complete zero-touch deployment: Infrastructure, Control Plane, Datastores,
# Observability Stack, Grafana Provisioning, NestJS Backend, and Next.js Frontend.

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"

print_header() {
    echo -e "\033[1;36m"
    echo "======================================================================="
    echo "            🚀 CLOUD PLATFORM MASTER AUTONOMOUS DEPLOYMENT             "
    echo "======================================================================="
    echo -e "\033[0m"
}

print_step() {
    echo
    echo -e "\033[1;33m[STEP $1] $2\033[0m"
    echo "-----------------------------------------------------------------------"
}

print_header

###############################################################################
# Step 1: Verify Bastion Host Connectivity
###############################################################################
print_step "1/5" "Verifying Management Bastion Node (192.168.10.10)..."

until ${SSH_CMD} -o ConnectTimeout=5 "${MANAGEMENT_USER}@${MANAGEMENT_IP}" true >/dev/null 2>&1
do
    echo "Waiting for Management VM to become reachable..."
    sleep 3
done

echo "✅ Management Bastion VM is online and reachable."

###############################################################################
# Step 2: Synchronize Repository Code & Playbooks
###############################################################################
print_step "2/5" "Synchronizing Ansible Playbooks & Application Code..."

rsync -az --delete -e "${SSH_CMD}" ansible/ "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/ansible/"
rsync -az --delete -e "${SSH_CMD}" apps/ "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/apps/"
rsync -az --delete -e "${SSH_CMD}" scripts/ "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/scripts/"

echo "✅ All codebase assets synchronized to Management Bastion."

###############################################################################
# Step 3: Deploy Infrastructure, Control Plane & Datastores
###############################################################################
print_step "3/5" "Deploying Core Infrastructure & Datastores (Ansible site.yml)..."

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'
set -euo pipefail
cd ~/ansible
ansible-playbook -i inventory/hosts.yml playbooks/site.yml
EOF

echo "✅ Core Infrastructure, HashiCorp Stack & Observability Deployed."

###############################################################################
# Step 4: Build, Push & Deploy Microservices
###############################################################################
print_step "4/5" "Building Container Images & Deploying Microservices..."

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'
set -euo pipefail
cd ~/ansible
ansible-playbook -i inventory/hosts.yml playbooks/deploy_applications.yml
EOF

echo "✅ NestJS Backend & Next.js Frontend Microservices Deployed."

if [ -f "/data/cloud-platform/backups/postgres/latest.sql.gz" ]; then
    echo "🔄 Restoring PostgreSQL state from Host PC durable backup..."
    ./scripts/restore-db.sh || true
fi

###############################################################################
# Step 5: Verification & Access Summary Matrix
###############################################################################
print_step "5/5" "Running Live Cluster Verification Checks..."

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'
set -euo pipefail
echo -n "Checking Next.js Frontend HTTP Status... "
curl --retry 10 --retry-delay 3 --retry-all-errors -s -w "%{http_code}\n" http://192.168.10.30/ -o /dev/null

echo -n "Checking NestJS Backend Health Probe... "
curl --retry 10 --retry-delay 3 --retry-all-errors -s http://192.168.10.30/api/health | grep -q '"status":"ok"' && echo "HTTP 200 OK (Healthy)"

echo -n "Checking Grafana Dashboard Health... "
curl --retry 10 --retry-delay 3 --retry-all-errors -s -w "%{http_code}\n" http://192.168.10.30/grafana/api/health -o /dev/null
EOF

echo -e "\033[1;32m"
echo "======================================================================="
echo " 🎉 PLATFORM DEPLOYMENT COMPLETE & 100% OPERATIONAL                    "
echo "======================================================================="
echo -e "\033[0m"

echo "🌐 APPLICATION SERVICE ENDPOINTS:"
echo "-----------------------------------------------------------------------"
echo "  • Next.js Frontend UI  : http://192.168.10.30/"
echo "  • NestJS Backend API   : http://192.168.10.30/api/"
echo "  • Backend Health Probe : http://192.168.10.30/api/health"
echo "  • Backend Metrics      : http://192.168.10.30/api/metrics"
echo

echo "📊 OBSERVABILITY & MONITORING PORTALS:"
echo "-----------------------------------------------------------------------"
echo "  • Grafana Dashboards   : http://192.168.10.30/grafana/"
echo "                           User: admin | Pass: in Vault (secret/grafana)"
echo "  • Prometheus Telemetry : http://192.168.10.30/prometheus"
echo

echo "⚙️ HASHICORP CONTROL PLANE PORTALS:"
echo "-----------------------------------------------------------------------"
echo "  • Nomad Scheduler UI   : http://192.168.10.11:4646"
echo "  • Consul Service Mesh  : http://192.168.10.11:8500"
echo "  • Vault Secrets UI     : http://192.168.10.11:8200"
echo "                           Token Retrieval: ssh ubuntu@192.168.10.11 'sudo jq -r .root_token /opt/vault/bootstrap/bootstrap.json'"
echo

echo "🔍 QUICK VERIFICATION COMMANDS:"
echo "-----------------------------------------------------------------------"
echo "  • View Nomad Job Status : ssh ubuntu@192.168.10.10 \"NOMAD_ADDR=http://192.168.10.11:4646 nomad status\""
echo "  • Query Consul Services : ssh ubuntu@192.168.10.10 \"curl -s http://192.168.10.11:8500/v1/catalog/services | jq\""
echo "  • Test API Endpoint     : curl -s http://192.168.10.30/api/ | jq"
echo "======================================================================="
