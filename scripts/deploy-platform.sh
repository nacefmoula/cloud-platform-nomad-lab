#!/usr/bin/env bash

set -euo pipefail

# ==========================================================
# Cloud Platform
# Deploy Platform
# ==========================================================

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"

SSH_OPTIONS=(
    -o StrictHostKeyChecking=no
    -o UserKnownHostsFile=/dev/null
)

print_step() {
    echo
    echo "=========================================================="
    echo "$1"
    echo "=========================================================="
}

print_step "Cloud Platform - Deploy Platform"

###########################################################
# 1. Verify Management Node Connectivity
###########################################################

echo "[1/4] Verifying Management VM..."

until ssh "${SSH_OPTIONS[@]}" \
    -o ConnectTimeout=5 \
    "${MANAGEMENT_USER}@${MANAGEMENT_IP}" true >/dev/null 2>&1
do
    sleep 2
done

echo "Management VM reachable."

###########################################################
# 2. Deploy Platform
###########################################################

echo "[2/4] Deploying platform..."

ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

set -euo pipefail

cd ~/ansible

ansible-playbook \
    -i inventory/hosts.yml \
    playbooks/site.yml

EOF

###########################################################
# 3. Validate Platform
###########################################################

echo "[3/4] Validating platform..."

ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

set -euo pipefail

cd ~/ansible

ansible-playbook \
    -i inventory/hosts.yml \
    playbooks/cluster_validation.yml

EOF

###########################################################
# 4. Deployment Summary
###########################################################

echo
echo "=========================================================="
echo "Platform successfully deployed."
echo "=========================================================="
echo
echo "Management"
echo "  SSH        : ssh ${MANAGEMENT_USER}@${MANAGEMENT_IP}"
echo
echo "HashiCorp Services"
echo "  Nomad UI   : http://192.168.10.11:4646"
echo "  Consul UI  : http://192.168.10.11:8500"
echo "  Vault UI   : http://192.168.10.11:8200"
echo
echo "Ingress"
echo "  Traefik    : http://192.168.10.30"
echo "  Dashboard  : http://192.168.10.30:8080"
echo
echo "=========================================================="
