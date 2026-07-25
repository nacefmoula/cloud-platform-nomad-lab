#!/usr/bin/env bash

set -euo pipefail

# =============================================================================
# 💾 Cloud Platform - Automated PostgreSQL Database Backup Script
# =============================================================================
# Connects to running PostgreSQL allocation in Nomad, streams compressed dump,
# and saves snapshot locally to Host PC durable storage (/data/cloud-platform/backups/).

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -T"

HOST_BACKUP_DIR="/data/cloud-platform/backups/postgres"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${HOST_BACKUP_DIR}/postgres_backup_${TIMESTAMP}.sql.gz"
LATEST_FILE="${HOST_BACKUP_DIR}/latest.sql.gz"

CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}=======================================================================${NC}"
echo -e "${BOLD} 💾 STARTING AUTOMATED POSTGRESQL DATABASE BACKUP                      ${NC}"
echo -e "${CYAN}=======================================================================${NC}"

mkdir -p "${HOST_BACKUP_DIR}"

echo -e "${YELLOW}[1/3] Locating PostgreSQL allocation in Nomad cluster...${NC}"

PG_ALLOC_ID=$(${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" "NOMAD_ADDR=http://192.168.10.11:4646 nomad job status postgres 2>/dev/null | grep -E '^[0-9a-f]{8}' | head -n 1 | awk '{print \$1}'" || true)

if [ -z "${PG_ALLOC_ID}" ]; then
    echo -e "\033[1;31mError: No running PostgreSQL allocation found in Nomad cluster.\033[0m"
    exit 1
fi

echo -e "${GREEN}Found active PostgreSQL Allocation ID: ${PG_ALLOC_ID}${NC}"

echo -e "${YELLOW}[2/3] Streaming pg_dumpall from container to Host PC...${NC}"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec ${PG_ALLOC_ID} pg_dumpall -U postgres" \
    | gzip -9 > "${BACKUP_FILE}"

cp "${BACKUP_FILE}" "${LATEST_FILE}"

FILE_SIZE=$(du -h "${BACKUP_FILE}" | awk '{print $1}')

echo -e "${YELLOW}[3/3] Verifying database snapshot file...${NC}"

if [ -s "${BACKUP_FILE}" ]; then
    echo
    echo -e "${GREEN}=======================================================================${NC}"
    echo -e "${GREEN} 🎉 DATABASE BACKUP COMPLETED SUCCESSFULLY                              ${NC}"
    echo -e "${GREEN}=======================================================================${NC}"
    echo -e "  • Snapshot File : ${BOLD}${BACKUP_FILE}${NC}"
    echo -e "  • Latest Pointer: ${BOLD}${LATEST_FILE}${NC}"
    echo -e "  • Backup Size   : ${BOLD}${FILE_SIZE}${NC}"
    echo -e "  • Persistence   : ${GREEN}Anchored to Host PC (Immune to terraform destroy)${NC}"
    echo -e "${GREEN}=======================================================================${NC}"
else
    echo -e "\033[1;31mError: Backup file is empty or corrupt.\033[0m"
    exit 1
fi
