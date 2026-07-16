#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="/data/cloud-platform"

cd "${PROJECT_ROOT}/terraform"

terraform destroy -auto-approve
