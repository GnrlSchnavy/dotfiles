#!/usr/bin/env bash
# Tests for system/bin/claude-deepinfra.sh, the hub's launcher that runs
# Claude Code on DeepSeek through DeepInfra. A stub `claude` on PATH records
# the arguments and environment the launcher hands over.
#
# Runs the script from the repo by default; CLAUDE_DEEPINFRA=<path> runs a
# built launcher instead (the hub job in .github/workflows/check.yml).
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
# An explicit template: macOS mktemp ignores $TMPDIR without one, and the
# Claude sandbox only lets commands write under $TMPDIR.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/claude-deepinfra.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failed=0
pass() { printf 'ok    claude-deepinfra: %s\n' "$1"; }
fail() { printf 'FAIL  claude-deepinfra: %s\n' "$1"; failed=1; }
check() { if [ "$1" -eq 0 ]; then pass "$2"; else fail "$2"; fi; }

model='deepseek-ai/DeepSeek-V4.1-Flash-1214[1m]'

mkdir -p "$tmp/bin"
cat >"$tmp/bin/claude" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do printf 'ARG=%s\n' "\$a"; done >"$tmp/args"
env >"$tmp/env"
EOF
chmod +x "$tmp/bin/claude"

launch() {
  rm -f "$tmp/args" "$tmp/env"
  if [ -n "${CLAUDE_DEEPINFRA:-}" ]; then
    PATH="$tmp/bin:$PATH" "$CLAUDE_DEEPINFRA" "$@"
  else
    PATH="$tmp/bin:$PATH" bash "$repo/system/bin/claude-deepinfra.sh" "$@"
  fi
}
has_env() { grep -qxF "$1" "$tmp/env" 2>/dev/null; }
lacks_var() { [ -f "$tmp/env" ] && ! grep -q "^$1=" "$tmp/env"; }
has_arg() { grep -qxF "ARG=$1" "$tmp/args" 2>/dev/null; }

# A run the way T3 starts it: a key from the pod, the subscription token
# still in the environment, and a Claude model picked in the app.
DEEPINFRA_API_KEY=test-key CLAUDE_CODE_OAUTH_TOKEN=sub-token ANTHROPIC_API_KEY=other-key \
  launch -p hello --model claude-opus-5-5 --fallback-model claude-haiku-5-5 \
  --model=claude-sonnet-5-5 --fallback-model=claude-haiku-5-5 >/dev/null 2>"$tmp/err"
check $? "runs claude when the key is set"

has_env "ANTHROPIC_BASE_URL=https://api.deepinfra.com/anthropic"
check $? "points Claude Code at DeepInfra's Anthropic API"
has_env "ANTHROPIC_AUTH_TOKEN=test-key"
check $? "authenticates with the DeepInfra key"

all_slots=0
for var in ANTHROPIC_MODEL ANTHROPIC_DEFAULT_FABLE_MODEL ANTHROPIC_DEFAULT_OPUS_MODEL \
  ANTHROPIC_DEFAULT_SONNET_MODEL ANTHROPIC_DEFAULT_HAIKU_MODEL CLAUDE_CODE_SUBAGENT_MODEL; do
  has_env "$var=$model" || {
    all_slots=1
    echo "      $var is not $model"
  }
done
check $all_slots "maps every model slot, subagents included, to DeepSeek"

lacks_var CLAUDE_CODE_OAUTH_TOKEN
check $? "drops the subscription token"
lacks_var ANTHROPIC_API_KEY
check $? "drops ANTHROPIC_API_KEY"
lacks_var DEEPINFRA_API_KEY
check $? "drops the raw DEEPINFRA_API_KEY"

has_arg -p && has_arg hello
check $? "passes other arguments through unchanged"
count_arg() { grep -cxF "ARG=$1" "$tmp/args" 2>/dev/null; }
[ "$(count_arg --model)" = 1 ] && [ "$(count_arg --fallback-model)" = 1 ] &&
  [ "$(count_arg "$model")" = 2 ] &&
  has_arg "--model=$model" && has_arg "--fallback-model=$model"
check $? "rewrites --model and --fallback-model (both spellings) to DeepSeek"
[ -f "$tmp/args" ] && ! grep -q 'claude-' "$tmp/args"
check $? "leaves no Claude model id in the arguments"

# No arguments at all (bash 3.2 and set -u must not trip on an empty list).
DEEPINFRA_API_KEY=test-key launch >/dev/null 2>&1 && [ -f "$tmp/env" ]
check $? "runs with no arguments"

# A missing or empty key stops before Claude Code (and any request) starts.
for value in unset empty; do
  if [ "$value" = unset ]; then
    env -u DEEPINFRA_API_KEY CLAUDE_CODE_OAUTH_TOKEN=sub-token bash -c \
      "$(declare -f launch); tmp='$tmp' repo='$repo' CLAUDE_DEEPINFRA='${CLAUDE_DEEPINFRA:-}' launch -p hi" \
      >/dev/null 2>"$tmp/err"
  else
    DEEPINFRA_API_KEY='' CLAUDE_CODE_OAUTH_TOKEN=sub-token launch -p hi >/dev/null 2>"$tmp/err"
  fi
  rc=$?
  [ "$rc" -ne 0 ] && [ ! -f "$tmp/env" ] && grep -q DEEPINFRA_API_KEY "$tmp/err"
  check $? "with the key $value it fails, names DEEPINFRA_API_KEY and never starts claude"
done

exit $failed
