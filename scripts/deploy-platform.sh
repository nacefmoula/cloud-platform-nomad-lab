#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="/data/cloud-platform"
TERRAFORM_DIR="${PROJECT_ROOT}/terraform"

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"

echo
echo "======================================================="
echo " Cloud Platform Full Deployment"
echo "======================================================="
echo

##########################################################
# Terraform
##########################################################

echo
echo "[1/5] Terraform Apply"
echo

cd "${TERRAFORM_DIR}"

terraform apply -auto-approve

##########################################################
# Bootstrap
##########################################################

echo
echo "[2/5] Bootstrap Management"
echo

cd "${PROJECT_ROOT}"

./scripts/bootstrap-management.sh

##########################################################
# Ansible Deployment
##########################################################

echo
echo "[3/5] Deploy Infrastructure"
echo

ssh "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

cd ~/ansible

ansible-playbook playbooks/site.yml

EOF

##########################################################
# Validation
##########################################################

echo
echo "[4/5] Cluster Validation"
echo

ssh "${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

cd ~/ansible

ansible-playbook playbooks/cluster_validation.yml

EOF

##########################################################
# Finished
##########################################################

echo
echo "[5/5] Deployment Completed"
echo

echo "======================================================="
echo "Platform successfully deployed."
echo
echo "Nomad UI     : http://192.168.10.11:4646"
echo "Consul UI    : http://192.168.10.11:8500"
echo "Vault UI     : http://192.168.10.11:8200"
echo
echo "======================================================="
