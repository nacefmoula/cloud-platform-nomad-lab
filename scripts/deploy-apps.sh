#!/usr/bin/env bash

set -euo pipefail

# =============================================================================
# Microservices Automated CI/CD Deployment Script
# =============================================================================

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"

echo "=========================================================="
echo "🚀 Cloud Platform - CI/CD Microservices Deployment"
echo "=========================================================="

echo "[1/3] Syncing Application Source Code & Ansible Playbooks..."
rsync -az --delete -e "${SSH_CMD}" apps/ "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/apps/"
rsync -az --delete -e "${SSH_CMD}" ansible/ "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/ansible/"

echo "[2/3] Executing Deployment Pipeline on Management Bastion..."
${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'
set -euo pipefail
cd ~/ansible
ansible-playbook -i inventory/hosts.yml playbooks/deploy_applications.yml
EOF

echo "[3/3] Deployment Pipeline Complete!"
echo "=========================================================="
echo "Frontend UI : http://192.168.10.30/"
echo "Backend API : http://192.168.10.30/api/"
echo "=========================================================="
