#!/usr/bin/env bash
# Re-runs the jobs of a failed workflow run that GitHub cancelled because no
# hosted runner picked them up within ~15 min ("starved"): no steps ran, and
# the job's annotation says it was not acquired by a runner. Only when
# starvation is the run's sole failure — a real failure or a job superseded
# by a newer push (cancel-in-progress) means no retry. One starved job is
# re-run on its own (its dependents follow); several, the whole run.
#
# Called by .github/workflows/retry-starved.yml with GH_TOKEN and GH_REPO set.
# Usage: scripts/ci-retry-starved.sh <run-id> <attempt>
set -euo pipefail

run="$1"
attempt="$2"
api='repos/{owner}/{repo}/actions'
not_acquired='was not acquired by Runner'

starved=()
while IFS=$'\t' read -r id conclusion steps name; do
  case "$conclusion" in success | skipped | neutral) continue ;; esac
  if [ "$conclusion" = cancelled ] && [ "$steps" = 0 ] &&
    gh api "repos/{owner}/{repo}/check-runs/$id/annotations" --jq '.[].message' |
    grep -qF "$not_acquired"; then
    echo "starved: $name"
    starved+=("$id")
  else
    echo "no retry: $name concluded $conclusion after $steps steps, not starved of a runner"
    exit 0
  fi
done < <(gh api "$api/runs/$run/attempts/$attempt/jobs?per_page=100" \
  --jq '.jobs[] | [.id, .conclusion, (.steps | length), .name] | @tsv')

case ${#starved[@]} in
  0) echo "no retry: nothing failed" ;;
  1) gh api -X POST "$api/jobs/${starved[0]}/rerun" ;;
  *) gh api -X POST "$api/runs/$run/rerun" ;;
esac
