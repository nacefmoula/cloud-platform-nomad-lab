#!/usr/bin/env bash

set -euo pipefail

# =============================================================================
# 💾 Cloud Platform - Automated Dual-Tier Database Backup Engine
# =============================================================================
# Streams PostgreSQL database snapshots to both:
#   1. Host PC Durable Storage Repository (/data/cloud-platform/backups/postgres/)
#   2. MinIO S3 Object Storage Engine (s3://postgres-backups/)

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -T"

HOST_BACKUP_DIR="/data/cloud-platform/backups/postgres"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE_NAME="postgres_backup_${TIMESTAMP}.sql.gz"
BACKUP_FILE="${HOST_BACKUP_DIR}/${BACKUP_FILE_NAME}"
LATEST_FILE="${HOST_BACKUP_DIR}/latest.sql.gz"

CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
MAGENTA='\033[1;35m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}=======================================================================${NC}"
echo -e "${BOLD} 💾 STARTING DUAL-TIER POSTGRESQL DATABASE BACKUP ENGINE               ${NC}"
echo -e "${CYAN}=======================================================================${NC}"

mkdir -p "${HOST_BACKUP_DIR}"

echo -e "${YELLOW}[1/4] Locating PostgreSQL allocation in Nomad cluster...${NC}"

PG_ALLOC_ID=$(${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" "NOMAD_ADDR=http://192.168.10.11:4646 nomad job status postgres 2>/dev/null | grep -E '^[0-9a-f]{8}' | head -n 1 | awk '{print \$1}'" || true)

if [ -z "${PG_ALLOC_ID}" ]; then
    echo -e "\033[1;31mError: No running PostgreSQL allocation found in Nomad cluster.\033[0m"
    exit 1
fi

echo -e "${GREEN}Found active PostgreSQL Allocation ID: ${PG_ALLOC_ID}${NC}"

echo -e "${YELLOW}[2/4] Streaming pg_dumpall from container to Host PC...${NC}"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec ${PG_ALLOC_ID} pg_dumpall -U postgres" \
    | gzip -9 > "${BACKUP_FILE}"

cp "${BACKUP_FILE}" "${LATEST_FILE}"

FILE_SIZE=$(du -h "${BACKUP_FILE}" | awk '{print $1}')

echo -e "${YELLOW}[3/4] Mirroring database snapshot to MinIO S3 Object Store...${NC}"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" "
  if [ ! -f /tmp/mc ]; then
    curl -sL https://dl.min.io/client/mc/release/linux-amd64/mc -o /tmp/mc && chmod +x /tmp/mc
  fi
  export NOMAD_ADDR=http://192.168.10.11:4646
  MINIO_ALLOC_ID=\$(nomad job status minio | grep -E '^[0-9a-f]{8}' | grep -w running | head -n 1 | awk '{print \$1}')
  MINIO_USER=\$(nomad alloc exec -i=false -t=false \"\${MINIO_ALLOC_ID}\" sh -c 'echo \"\$MINIO_ROOT_USER\"')
  MINIO_PASS=\$(nomad alloc exec -i=false -t=false \"\${MINIO_ALLOC_ID}\" sh -c 'echo \"\$MINIO_ROOT_PASSWORD\"')
  /tmp/mc alias set localminio http://192.168.10.21:9000 \"\${MINIO_USER}\" \"\${MINIO_PASS}\" >/dev/null || exit 1
  /tmp/mc mb --ignore-existing localminio/postgres-backups >/dev/null 2>&1 || true
"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "/tmp/mc pipe localminio/postgres-backups/${BACKUP_FILE_NAME} >/dev/null" < "${BACKUP_FILE}"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "/tmp/mc pipe localminio/postgres-backups/latest.sql.gz >/dev/null" < "${BACKUP_FILE}"

echo -e "${YELLOW}[4/4] Verifying dual-tier database snapshots...${NC}"

if [ -s "${BACKUP_FILE}" ]; then
    echo
    echo -e "${GREEN}=======================================================================${NC}"
    echo -e "${GREEN} 🎉 DUAL-TIER DATABASE BACKUP COMPLETED SUCCESSFULLY                    ${NC}"
    echo -e "${GREEN}=======================================================================${NC}"
    echo -e "  • Snapshot File  : ${BOLD}${BACKUP_FILE}${NC}"
    echo -e "  • Latest Pointer : ${BOLD}${LATEST_FILE}${NC}"
    echo -e "  • Snapshot Size  : ${BOLD}${FILE_SIZE}${NC}"
    echo -e "  • Tier 1 (MinIO) : ${MAGENTA}s3://postgres-backups/${BACKUP_FILE_NAME} [ONLINE]${NC}"
    echo -e "  • Tier 2 (Host)  : ${GREEN}Host PC Storage Repository (Immune to destroy)${NC}"
    echo -e "${GREEN}=======================================================================${NC}"
else
    echo -e "\033[1;31mError: Backup file is empty or corrupt.\033[0m"
    exit 1
fi
