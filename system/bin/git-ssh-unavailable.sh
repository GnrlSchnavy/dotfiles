#!/usr/bin/env bash
#
# git-ssh-unavailable — the hub's core.sshCommand (nix/hub/default.nix).
#
# The hub has no SSH: no keys, and its network policy lets only HTTPS out, so
# a real ssh would hang until the TCP timeout. GitHub and GitLab SSH remotes
# are rewritten to HTTPS before they get here; anything else that reaches
# this, Azure DevOps above all (its HTTPS form can't be rewritten from the
# SSH one), fails at once and says what to use instead.
# Tests: tests/git-ssh-unavailable.sh.
set -euo pipefail

cat >&2 <<'MSG'
git: the hub has no SSH (no keys; only HTTPS gets out). Use the remote's HTTPS URL.
  Azure DevOps: https://dev.azure.com/<org>/<project>/_git/<repo>
  (from git@ssh.dev.azure.com:v3/<org>/<project>/<repo>)
MSG
exit 1
