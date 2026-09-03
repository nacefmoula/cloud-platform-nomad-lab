#!/usr/bin/env bash
# Root entry script delegating to scripts/deploy.sh
exec "$(dirname "$0")/scripts/deploy.sh" "$@"
