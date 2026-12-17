#!/usr/bin/env bash
#
# git-credential-env — the hub's git credential helper (nix/hub/default.nix).
#
# Implements the git-credential protocol on `get` using scoped tokens from
# the pod's environment (never written to disk, no SSH keys): GITHUB_TOKEN,
# GITLAB_TOKEN, and AZURE_DEVOPS_TOKEN for Sytac's Azure DevOps. Prints
# nothing when the operation isn't `get`, the protocol isn't HTTPS, the host
# isn't recognized, or the token env var is unset/empty, so git falls
# through. Tests: tests/git-credential-env.sh.
set -euo pipefail

[ "${1:-}" = get ] || exit 0
protocol=""
host=""
username=""
while IFS='=' read -r key value || [ -n "$key" ]; do
  [ -z "$key" ] && break
  case "$key" in
    protocol) protocol="$value" ;;
    host) host="$value" ;;
    username) username="$value" ;;
  esac
done
if [ -n "$protocol" ] && [ "$protocol" != https ]; then
  exit 0
fi
case "$host" in
  github.com)
    [ -n "${GITHUB_TOKEN:-}" ] || exit 0
    printf 'username=x-access-token\npassword=%s\n' "$GITHUB_TOKEN"
    ;;
  gitlab.com)
    [ -n "${GITLAB_TOKEN:-}" ] || exit 0
    printf 'username=oauth2\npassword=%s\n' "$GITLAB_TOKEN"
    ;;
  dev.azure.com)
    # Azure DevOps reads only the password, the PAT: keep the user part of an
    # https://<org>@dev.azure.com/… URL, or send a placeholder.
    [ -n "${AZURE_DEVOPS_TOKEN:-}" ] || exit 0
    printf 'username=%s\npassword=%s\n' "${username:-pat}" "$AZURE_DEVOPS_TOKEN"
    ;;
esac
