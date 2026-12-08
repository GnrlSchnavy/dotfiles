#!/usr/bin/env bash
# Fixtures for scripts/ci-retry-starved.sh, against a stub `gh` that serves
# a run's jobs and annotations and records the re-run it is asked for. A job
# GitHub cancelled for lack of a hosted runner ("starved": no steps, the
# annotation below) is re-run; anything else that failed means no retry.
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
script="$repo/scripts/ci-retry-starved.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/ci-retry.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
failed=0

starved="The job was not acquired by Runner of type hosted even after multiple attempts"
superseded="Canceling since a higher priority waiting request for fresh-install test-refs/pull/44/merge exists"

mkdir -p "$tmp/bin"
cat >"$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
# Stub: `gh api [-X POST] <path> [--jq <filter>]` from $FIX; POSTs logged.
[ "$1" = api ] || exit 1
shift
method=GET
[ "$1" = -X ] && { method="$2"; shift 2; }
path="$1"
shift
if [ "$method" = POST ]; then echo "POST $path" >>"$FIX/calls"; exit 0; fi
case "$path" in
  */attempts/*/jobs*) f="$FIX/jobs.json" ;;
  */check-runs/*/annotations)
    id="${path#*check-runs/}"
    f="$FIX/annotations-${id%%/*}.json"
    [ -f "$f" ] || f="$FIX/none.json"
    ;;
  *) exit 1 ;;
esac
if [ "${1:-}" = --jq ]; then jq -r "$2" "$f"; else cat "$f"; fi
EOF
chmod +x "$tmp/bin/gh"

# case <name> <want: the POSTed path, or "none"> <job>...
# A job is <id>:<conclusion>:<steps>[:<annotation>].
case_() {
  local name="$1" want="$2" job id conclusion steps note got
  shift 2
  export FIX="$tmp/$name"
  mkdir -p "$FIX"
  echo '[]' >"$FIX/none.json"
  : >"$FIX/calls"
  local jobs="[]"
  for job in "$@"; do
    IFS=: read -r id conclusion steps note <<<"$job"
    jobs="$(jq --argjson id "$id" --arg c "$conclusion" --argjson n "$steps" \
      '. + [{id: $id, name: "job \($id)", conclusion: $c, steps: [range($n) | {}]}]' <<<"$jobs")"
    [ -n "$note" ] && jq -n --arg m "$note" '[{message: $m}]' >"$FIX/annotations-$id.json"
  done
  jq -n --argjson j "$jobs" '{jobs: $j}' >"$FIX/jobs.json"
  PATH="$tmp/bin:$PATH" bash "$script" 7 1 >"$FIX/out" 2>&1 || { echo "exit $?" >>"$FIX/calls"; }
  got="$(cat "$FIX/calls")"
  [ -n "$got" ] || got=none
  if [ "$got" = "$want" ]; then
    printf 'ok    ci-retry: %s\n' "$name"
  else
    printf 'FAIL  ci-retry: %s (want %s, got %s)\n' "$name" "$want" "$got"
    sed 's/^/        /' "$FIX/out"
    failed=1
  fi
}

jobs_path='repos/{owner}/{repo}/actions/jobs'
runs_path='repos/{owner}/{repo}/actions/runs'
case_ "one leg starved: re-run that job" "POST $jobs_path/12/rerun" \
  10:success:9 11:success:20 "12:cancelled:0:$starved"
case_ "both legs starved: re-run the run" "POST $runs_path/7/rerun" \
  10:success:9 "11:cancelled:0:$starved" "12:cancelled:0:$starved"
case_ "checks starved: re-run it (its dependents follow)" "POST $jobs_path/10/rerun" \
  "10:cancelled:0:$starved" 11:skipped:0 12:skipped:0
case_ "superseded by a newer push: no retry" none \
  10:success:9 "11:cancelled:0:$superseded" "12:cancelled:0:$superseded"
case_ "cancelled with no annotation: no retry" none \
  10:success:9 11:success:20 12:cancelled:0
case_ "real failure: no retry" none \
  10:success:9 11:success:20 12:failure:14
case_ "starved next to a real failure: no retry" none \
  10:success:9 11:failure:14 "12:cancelled:0:$starved"
case_ "cancelled mid-job: no retry" none \
  10:success:9 11:success:20 "12:cancelled:6:$starved"
case_ "all green: no retry" none \
  10:success:9 11:success:20 12:success:21

exit $failed
