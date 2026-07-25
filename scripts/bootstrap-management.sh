#!/usr/bin/env bash

set -euo pipefail

# ==========================================================
# Cloud Platform
# Bootstrap Management VM
# ==========================================================

PROJECT_ROOT="/data/cloud-platform"
ANSIBLE_DIR="${PROJECT_ROOT}/ansible"

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"

# ==========================================================
# HashiCorp Versions
# ==========================================================

CONSUL_VERSION="1.21.2"
NOMAD_VERSION="1.10.2"
VAULT_VERSION="1.20.2"

HASHICORP_BASE_URL="https://releases.hashicorp.com"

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

print_step "Cloud Platform - Bootstrap Management VM"

###########################################################
# 1. Clean previous fingerprint
###########################################################

echo "[1/8] Cleaning SSH known_hosts..."

ssh-keygen -R "${MANAGEMENT_IP}" >/dev/null 2>&1 || true

###########################################################
# 2. Wait for SSH
###########################################################

echo "[2/8] Waiting for Management VM..."

until ssh "${SSH_OPTIONS[@]}" \
    -o ConnectTimeout=2 \
    "${MANAGEMENT_USER}@${MANAGEMENT_IP}" true >/dev/null 2>&1
do
    sleep 2
done

echo "Management VM reachable."

###########################################################
# 3. Wait for Cloud-Init
###########################################################

echo "[3/8] Waiting for Cloud-Init..."

ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
"sudo cloud-init status --wait"

###########################################################
# 4. Install bootstrap packages
###########################################################

echo "[4/8] Installing bootstrap packages..."

#shellcheck disable=SC2029
ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

set -e

if ! command -v ansible >/dev/null 2>&1; then

    sudo apt-get update

    sudo apt-get install -y \
        ansible \
        rsync \
        tree \
        jq \
        git \
        curl \
        wget \
        unzip \
        python3-pip \
        python3-venv

fi

mkdir -p ~/.ssh
chmod 700 ~/.ssh

EOF

###########################################################
# 5. Install administrator SSH identity
###########################################################

echo "[5/8] Installing administrator SSH identity..."

scp "${SSH_OPTIONS[@]}" \
~/.ssh/id_rsa \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/.ssh/id_rsa"

scp "${SSH_OPTIONS[@]}" \
~/.ssh/id_rsa.pub \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/.ssh/id_rsa.pub"

#shellcheck disable=SC2029
ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<'EOF'

chmod 700 ~/.ssh
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub

cat > ~/.ssh/config <<CONFIG
Host *
    IdentityFile ~/.ssh/id_rsa
    IdentitiesOnly yes
    StrictHostKeyChecking no
CONFIG

chmod 600 ~/.ssh/config

EOF

###########################################################
# 6. Prepare HashiCorp artifacts
###########################################################

echo "[6/8] Preparing HashiCorp artifacts..."

#shellcheck disable=SC2029,SC2087
ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<EOF

set -e

sudo mkdir -p \
    /opt/artifacts/consul \
    /opt/artifacts/nomad \
    /opt/artifacts/vault

cd /opt/artifacts

if [ ! -f consul/consul_${CONSUL_VERSION}_linux_amd64.zip ]; then

    echo "Downloading Consul ${CONSUL_VERSION}..."

    sudo wget -q --show-progress \
    ${HASHICORP_BASE_URL}/consul/${CONSUL_VERSION}/consul_${CONSUL_VERSION}_linux_amd64.zip \
    -O consul/consul_${CONSUL_VERSION}_linux_amd64.zip

fi

if [ ! -f nomad/nomad_${NOMAD_VERSION}_linux_amd64.zip ]; then

    echo "Downloading Nomad ${NOMAD_VERSION}..."

    sudo wget -q --show-progress \
    ${HASHICORP_BASE_URL}/nomad/${NOMAD_VERSION}/nomad_${NOMAD_VERSION}_linux_amd64.zip \
    -O nomad/nomad_${NOMAD_VERSION}_linux_amd64.zip

fi

if [ ! -f vault/vault_${VAULT_VERSION}_linux_amd64.zip ]; then

    echo "Downloading Vault ${VAULT_VERSION}..."

    sudo wget -q --show-progress \
    ${HASHICORP_BASE_URL}/vault/${VAULT_VERSION}/vault_${VAULT_VERSION}_linux_amd64.zip \
    -O vault/vault_${VAULT_VERSION}_linux_amd64.zip

fi

EOF

###########################################################
# 7. Synchronize Ansible repository
###########################################################

echo "[7/8] Synchronizing Ansible project..."

rsync \
    -az \
    --delete \
    -e "ssh ${SSH_OPTIONS[*]}" \
    "${ANSIBLE_DIR}/" \
    "${MANAGEMENT_USER}@${MANAGEMENT_IP}:/home/ubuntu/ansible/"

###########################################################
# 8. Validation
###########################################################

echo "[8/8] Validation..."

#shellcheck disable=SC2029
ssh "${SSH_OPTIONS[@]}" \
"${MANAGEMENT_USER}@${MANAGEMENT_IP}" <<EOF

set -e

echo
echo "=============================================="
echo "Management VM Bootstrap"
echo "=============================================="

echo
echo "Hostname:"
hostname

echo
echo "Cloud-Init:"
cloud-init status

echo
echo "Ansible:"
ansible --version | head -1

echo
echo "Repository:"
test -f ~/ansible/playbooks/site.yml && echo "Repository synchronized"

echo
echo "Artifacts:"

ls -lh /opt/artifacts/consul
ls -lh /opt/artifacts/nomad
ls -lh /opt/artifacts/vault

echo
echo "Bootstrap successful."

EOF

echo
echo "=========================================================="
echo "Bootstrap completed successfully."
echo "=========================================================="
