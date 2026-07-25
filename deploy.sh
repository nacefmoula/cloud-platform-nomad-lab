#!/usr/bin/env bash
# Root entry script delegating to scripts/deploy-platform.sh
exec "$(dirname "$0")/scripts/deploy-platform.sh" "$@"
