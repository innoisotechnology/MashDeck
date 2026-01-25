#!/usr/bin/env bash
set -euo pipefail

log_file="${IT2_NOTIFICATION_LOG:-/tmp/iterm2-notify.log}"
log_dir=$(dirname "$log_file")
mkdir -p "$log_dir"

payload="${IT2_NOTIFICATION_JSON:-}"
if [ -z "$payload" ]; then
  payload='{"title":"","body":"","timestamp":0}'
fi

printf '%s\n' "$payload" >> "$log_file"
