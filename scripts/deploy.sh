#!/usr/bin/env bash

set -euo pipefail

# ==========================================================
# Cloud Platform
# Full Deployment
# ==========================================================

PROJECT_ROOT="/data/cloud-platform"
TERRAFORM_DIR="${PROJECT_ROOT}/terraform"

print_step() {
    echo
    echo "=========================================================="
    echo "$1"
    echo "=========================================================="
}

print_step "Cloud Platform - Full Deployment"

###########################################################
# 1. Terraform Apply
###########################################################

echo "[1/4] Provisioning infrastructure..."

cd "${TERRAFORM_DIR}"

terraform apply -auto-approve

###########################################################
# 2. Bootstrap Management VM
###########################################################

echo "[2/4] Bootstrapping Management VM..."

cd "${PROJECT_ROOT}"

./scripts/bootstrap-management.sh

###########################################################
# 3. Deploy Platform
###########################################################

echo "[3/4] Deploying platform..."

./scripts/deploy-platform.sh

###########################################################
# 4. Validate Platform
###########################################################

echo "[4/4] Validating platform..."

./scripts/validate-platform.sh

###########################################################
# Finished
###########################################################

echo
echo "=========================================================="
echo "Cloud Platform deployed successfully."
echo "=========================================================="
