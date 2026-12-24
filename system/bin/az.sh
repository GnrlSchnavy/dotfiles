#!/usr/bin/env bash
# az [arguments...]
#
# The Azure CLI with the azure-devops extension, for the sytac profile and the
# hub (nix/profiles/sytac/az.nix, which puts the real az first on PATH and
# sets AZURE_EXTENSION_DIR to the extension).
#
# - Telemetry to Microsoft and the per-command log files under ~/.azure stay
#   off, however az is started (a shell, Claude's Bash tool, T3 Code). Claude's
#   sandbox can't write those logs, and az fails without them.
# - On the hub, the pod's AZURE_DEVOPS_TOKEN (Sytac's organization, Code only)
#   becomes the PAT the azure-devops extension reads, so `az repos pr` works
#   with no sign-in. The laptop has no token and keeps its `az login` session.
#   An AZURE_DEVOPS_EXT_PAT the caller set wins.
# Tests: tests/az.sh.
set -euo pipefail

export AZURE_CORE_COLLECT_TELEMETRY=false
export AZURE_LOGGING_ENABLE_LOG_FILE=false

if [ -z "${AZURE_DEVOPS_EXT_PAT:-}" ] && [ -n "${AZURE_DEVOPS_TOKEN:-}" ]; then
  export AZURE_DEVOPS_EXT_PAT="$AZURE_DEVOPS_TOKEN"
fi

exec az "$@"
