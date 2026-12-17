#!/usr/bin/env bash
# Tests for system/bin/git-ssh-unavailable.sh, the hub's core.sshCommand: the
# hub has no SSH (no keys, egress HTTPS only), so an SSH remote must fail at
# once with the HTTPS form to use, not hang until the TCP timeout.
#
# Runs the script from the repo by default; GIT_SSH_UNAVAILABLE=<path> runs a
# built one instead (the hub job in .github/workflows/check.yml).
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
# An explicit template: macOS mktemp ignores $TMPDIR without one, and the
# Claude sandbox only lets commands write under $TMPDIR.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/git-ssh-unavailable.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failed=0
pass() { printf 'ok    git-ssh-unavailable: %s\n' "$1"; }
fail() { printf 'FAIL  git-ssh-unavailable: %s\n' "$1"; failed=1; }

cmd="${GIT_SSH_UNAVAILABLE:-$repo/system/bin/git-ssh-unavailable.sh}"
[ -n "${GIT_SSH_UNAVAILABLE:-}" ] || cmd="bash $cmd"

# The way git calls it for a fetch of an Azure DevOps SSH remote, with no
# network involved: the command must never reach ssh. GIT_SSH_COMMAND and
# GIT_SSH would override core.sshCommand (Claude's sandbox sets one), so
# they're cleared.
start=$SECONDS
env -u GIT_SSH_COMMAND -u GIT_SSH GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
  GIT_TERMINAL_PROMPT=0 git -c core.sshCommand="$cmd" ls-remote git@ssh.dev.azure.com:v3/org/project/repo \
  >/dev/null 2>"$tmp/err"
status=$?
elapsed=$((SECONDS - start))

if [ "$status" -ne 0 ]; then pass "an SSH remote fails"; else fail "an SSH remote fails"; fi
if [ "$elapsed" -le 5 ]; then pass "within seconds (${elapsed}s)"; else fail "within seconds (${elapsed}s)"; fi
if grep -q 'no SSH' "$tmp/err"; then pass "says the hub has no SSH"; else fail "says the hub has no SSH"; fi
if grep -qF 'https://dev.azure.com/<org>/<project>/_git/<repo>' "$tmp/err"; then
  pass "names the Azure DevOps HTTPS form"
else
  fail "names the Azure DevOps HTTPS form"
fi
[ "$failed" -eq 0 ] || sed 's/^/      /' "$tmp/err"

exit $failed
