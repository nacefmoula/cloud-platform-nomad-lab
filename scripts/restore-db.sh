#!/usr/bin/env bash

set -euo pipefail

# =============================================================================
# 🔄 Cloud Platform - Automated PostgreSQL Database Restore Script
# =============================================================================
# Restores latest compressed snapshot (/data/cloud-platform/backups/postgres/latest.sql.gz)
# into freshly deployed PostgreSQL container and purges Redis cache.

MANAGEMENT_IP="192.168.10.10"
MANAGEMENT_USER="ubuntu"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -T"

HOST_BACKUP_DIR="/data/cloud-platform/backups/postgres"
LATEST_FILE="${HOST_BACKUP_DIR}/latest.sql.gz"

CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}=======================================================================${NC}"
echo -e "${BOLD} 🔄 STARTING AUTOMATED POSTGRESQL DATABASE RESTORE                     ${NC}"
echo -e "${CYAN}=======================================================================${NC}"

if [ ! -f "${LATEST_FILE}" ]; then
    echo -e "${YELLOW}No database backup snapshot found at ${LATEST_FILE}. Skipping restore.${NC}"
    exit 0
fi

FILE_SIZE=$(du -h "${LATEST_FILE}" | awk '{print $1}')
echo -e "${GREEN}Found latest database snapshot: ${LATEST_FILE} (${FILE_SIZE})${NC}"

echo -e "${YELLOW}[1/3] Locating PostgreSQL allocation in Nomad cluster...${NC}"

PG_ALLOC_ID=$(${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" "NOMAD_ADDR=http://192.168.10.11:4646 nomad job status postgres 2>/dev/null | grep -E '^[0-9a-f]{8}' | head -n 1 | awk '{print \$1}'" || true)

if [ -z "${PG_ALLOC_ID}" ]; then
    echo -e "\033[1;31mError: No running PostgreSQL allocation found in Nomad cluster.\033[0m"
    exit 1
fi

echo -e "${GREEN}Found active PostgreSQL Allocation ID: ${PG_ALLOC_ID}${NC}"

echo -e "${YELLOW}[2/3] Streaming latest.sql.gz into PostgreSQL container...${NC}"

zcat "${LATEST_FILE}" | ${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec -i ${PG_ALLOC_ID} psql -U postgres"

# pg_dumpall also restores the old role password: realign it with the one held in Vault.
# psql runs the backquoted command inside the container, so the password never leaves it.
printf '%s\n' "\\set pw \`echo \"\$POSTGRES_PASSWORD\"\`" "ALTER ROLE postgres PASSWORD :'pw';" \
    | ${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" \
    "NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec -i ${PG_ALLOC_ID} psql -v ON_ERROR_STOP=1 -U postgres"

echo -e "${YELLOW}[3/3] Purging Redis cache & restarting NestJS API for clean state...${NC}"

${SSH_CMD} "${MANAGEMENT_USER}@${MANAGEMENT_IP}" "
  REDIS_ALLOC_ID=\$(NOMAD_ADDR=http://192.168.10.11:4646 nomad job status redis 2>/dev/null | grep -E '^[0-9a-f]{8}' | head -n 1 | awk '{print \$1}')
  if [ -n \"\${REDIS_ALLOC_ID}\" ]; then
    NOMAD_ADDR=http://192.168.10.11:4646 nomad alloc exec \${REDIS_ALLOC_ID} sh -c 'redis-cli -a \"\$REDIS_PASSWORD\" FLUSHALL' || true
  fi
  NOMAD_ADDR=http://192.168.10.11:4646 nomad job restart -yes -on-error=fail backend-api >/dev/null 2>&1 || true
"

echo
echo -e "${GREEN}=======================================================================${NC}"
echo -e "${GREEN} 🎉 DATABASE RESTORATION COMPLETED SUCCESSFULLY                        ${NC}"
echo -e "${GREEN}=======================================================================${NC}"
echo -e "  • Snapshot Restored: ${BOLD}${LATEST_FILE}${NC}"
echo -e "  • Application State: ${GREEN}PostgreSQL tables restored & Redis cache invalidated${NC}"
echo -e "${GREEN}=======================================================================${NC}"
