#!/usr/bin/env bash
# Root entry script delegating to scripts/destroy-platform.sh
exec "$(dirname "$0")/scripts/destroy-platform.sh" "$@"
