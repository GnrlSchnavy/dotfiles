#!/usr/bin/env bash
# claude-deepinfra [claude arguments...]
#
# Claude Code on DeepSeek through DeepInfra's Anthropic-compatible API, for
# the hub's "DeepSeek (DeepInfra)" T3 provider instance (Binary path
# `claude-deepinfra`, nix/hub/default.nix). It shares ~/.claude with the
# subscription instance.
#
# - Authenticates with DEEPINFRA_API_KEY (the pod's t3-hub-credentials) as
#   ANTHROPIC_AUTH_TOKEN, which outranks every other Claude Code credential.
# - Maps every model slot, subagents included, to one DeepSeek id and
#   rewrites --model/--fallback-model to it: DeepInfra serves an unmapped
#   Claude id as the Claude model it resells, at Claude prices.
# - Drops the subscription token and the raw key, so a DeepSeek thread's
#   commands can't print them into what is sent to DeepInfra.
set -euo pipefail

# Pinned like every other version on the hub; [1m] tells Claude Code the
# model has a 1M-token context window (otherwise it assumes 200K).
model='deepseek-ai/DeepSeek-V4.1-Flash-1214[1m]'

if [ -z "${DEEPINFRA_API_KEY:-}" ]; then
  echo "claude-deepinfra: DEEPINFRA_API_KEY is not set (t3-hub-credentials, item deepinfra-api-key)" >&2
  exit 1
fi

export ANTHROPIC_BASE_URL=https://api.deepinfra.com/anthropic
export ANTHROPIC_AUTH_TOKEN="$DEEPINFRA_API_KEY"
export ANTHROPIC_MODEL="$model"
export ANTHROPIC_DEFAULT_FABLE_MODEL="$model"
export ANTHROPIC_DEFAULT_OPUS_MODEL="$model"
export ANTHROPIC_DEFAULT_SONNET_MODEL="$model"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="$model"
export CLAUDE_CODE_SUBAGENT_MODEL="$model"
unset CLAUDE_CODE_OAUTH_TOKEN ANTHROPIC_API_KEY DEEPINFRA_API_KEY

args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --model | --fallback-model)
      args+=("$1" "$model")
      shift
      [ $# -gt 0 ] && shift
      ;;
    --model=* | --fallback-model=*)
      args+=("${1%%=*}=$model")
      shift
      ;;
    *)
      args+=("$1")
      shift
      ;;
  esac
done

exec claude ${args[@]+"${args[@]}"}
