#!/usr/bin/env bash
# Tests for system/bin/az.sh, the `az` launcher of the sytac profile and the
# hub (nix/profiles/sytac/az.nix). A stub `az` first on PATH records the
# arguments and environment the launcher hands over.
#
# Runs the script from the repo only: in the built launcher the real az comes
# first on PATH, so no stub can stand in. The hub job in
# .github/workflows/check.yml runs the built one against the real CLI.
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
# An explicit template: macOS mktemp ignores $TMPDIR without one, and the
# Claude sandbox only lets commands write under $TMPDIR.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/az.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failed=0
pass() { printf 'ok    az: %s\n' "$1"; }
fail() { printf 'FAIL  az: %s\n' "$1"; failed=1; }
check() { if [ "$1" -eq 0 ]; then pass "$2"; else fail "$2"; fi; }

mkdir -p "$tmp/bin"
cat >"$tmp/bin/az" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do printf 'ARG=%s\n' "\$a"; done >"$tmp/args"
env >"$tmp/env"
exit "\${STUB_EXIT:-0}"
EOF
chmod +x "$tmp/bin/az"

# launch [VAR=value ...] [-- az arguments ...], with none of az's variables
# inherited from the caller.
launch() {
  local vars=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do
    vars+=("$1")
    shift
  done
  [ $# -gt 0 ] && shift
  rm -f "$tmp/args" "$tmp/env"
  env -u AZURE_DEVOPS_TOKEN -u AZURE_DEVOPS_EXT_PAT -u AZURE_CORE_COLLECT_TELEMETRY \
    -u AZURE_LOGGING_ENABLE_LOG_FILE ${vars[@]+"${vars[@]}"} PATH="$tmp/bin:$PATH" \
    bash "$repo/system/bin/az.sh" ${1+"$@"}
}
has_env() { grep -qxF "$1" "$tmp/env" 2>/dev/null; }
lacks_var() { [ -f "$tmp/env" ] && ! grep -q "^$1=" "$tmp/env"; }

# The hub: the pod's token, an agent opening a pull request.
launch AZURE_DEVOPS_TOKEN=pod-token -- repos pr create --title 'two words' >/dev/null 2>&1
check $? "runs az"
has_env AZURE_DEVOPS_EXT_PAT=pod-token
check $? "hands AZURE_DEVOPS_TOKEN over as AZURE_DEVOPS_EXT_PAT"
has_env AZURE_CORE_COLLECT_TELEMETRY=false
check $? "turns telemetry off"
has_env AZURE_LOGGING_ENABLE_LOG_FILE=false
check $? "turns the per-command log file off"
printf 'ARG=%s\n' repos pr create --title 'two words' | cmp -s - "$tmp/args"
check $? "passes the arguments through unchanged"

# A caller can't turn them back on.
launch AZURE_CORE_COLLECT_TELEMETRY=true AZURE_LOGGING_ENABLE_LOG_FILE=true -- version >/dev/null 2>&1
has_env AZURE_CORE_COLLECT_TELEMETRY=false && has_env AZURE_LOGGING_ENABLE_LOG_FILE=false
check $? "keeps telemetry and the log file off when the caller turned them on"

launch AZURE_DEVOPS_TOKEN=pod-token AZURE_DEVOPS_EXT_PAT=own-pat -- version >/dev/null 2>&1
has_env AZURE_DEVOPS_EXT_PAT=own-pat
check $? "keeps an AZURE_DEVOPS_EXT_PAT the caller set"

# The laptop: no token, so `az login`'s session stays in charge.
for value in unset empty; do
  if [ "$value" = unset ]; then
    launch -- version >/dev/null 2>&1
  else
    launch AZURE_DEVOPS_TOKEN= -- version >/dev/null 2>&1
  fi
  lacks_var AZURE_DEVOPS_EXT_PAT
  check $? "with the token $value it sets no AZURE_DEVOPS_EXT_PAT"
done

launch STUB_EXIT=3 -- repos pr show --id 1 >/dev/null 2>&1
[ $? -eq 3 ]
check $? "returns az's exit code"

# No arguments at all (bash 3.2 and set -u must not trip on an empty list).
launch >/dev/null 2>&1 && [ -f "$tmp/env" ] && [ ! -s "$tmp/args" ]
check $? "runs with no arguments"

exit $failed
