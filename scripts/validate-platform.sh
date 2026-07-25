#!/usr/bin/env bash

set -euo pipefail

# ==========================================================
# Cloud Platform
# Validate Platform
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

print_step "Cloud Platform - Validate Platform"

###########################################################
# 1. Verify Management VM
###########################################################

echo "[1/3] Verifying Management VM..."

until ssh "${SSH_OPTIONS[@]}" \
    -o ConnectTimeout=5 \
    "${MANAGEMENT_USER}@${MANAGEMENT_IP}" true >/dev/null 2>&1
do
    sleep 2
done

echo "Management VM reachable."

###########################################################
# 2. Run Cluster Validation
###########################################################

echo "[2/3] Running cluster validation..."

#shellcheck disable=SC2029
ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

set -euo pipefail

cd ~/ansible

ansible-playbook \
    -i inventory/hosts.yml \
    playbooks/cluster_validation.yml

EOF

###########################################################
# 3. Finished
###########################################################

echo
echo "=========================================================="
echo "Platform validation completed successfully."
echo "=========================================================="
