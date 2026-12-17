#!/usr/bin/env bash
# Tests for system/bin/git-credential-env.sh, the hub's git credential
# helper: it answers GitHub, GitLab and Sytac's Azure DevOps from scoped
# tokens in the pod's environment, and stays silent otherwise so git falls
# through.
#
# Runs the script from the repo by default; GIT_CREDENTIAL_ENV=<path> runs a
# built helper instead (the hub job in .github/workflows/check.yml).
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
failed=0
pass() { printf 'ok    git-credential-env: %s\n' "$1"; }
fail() { printf 'FAIL  git-credential-env: %s\n' "$1"; failed=1; }

# helper <operation> <request lines…>: the helper's answer, with the pod's
# three tokens set unless the caller overrides them.
helper() {
  local op="$1"
  shift
  local -a cmd=(bash "$repo/system/bin/git-credential-env.sh")
  [ -n "${GIT_CREDENTIAL_ENV:-}" ] && cmd=("$GIT_CREDENTIAL_ENV")
  printf '%s\n' "$@" "" | env GITHUB_TOKEN="${GH-gh-token}" GITLAB_TOKEN="${GL-gl-token}" \
    AZURE_DEVOPS_TOKEN="${AZ-az-token}" "${cmd[@]}" "$op" 2>&1
}
expect() {
  local name="$1" want="$2" got="$3"
  if [ "$got" = "$want" ]; then pass "$name"; else
    fail "$name"
    printf '      want: %s\n      got:  %s\n' "${want//$'\n'/ | }" "${got//$'\n'/ | }"
  fi
}

expect "GitHub from GITHUB_TOKEN" $'username=x-access-token\npassword=gh-token' \
  "$(helper get protocol=https host=github.com)"
expect "GitLab from GITLAB_TOKEN" $'username=oauth2\npassword=gl-token' \
  "$(helper get protocol=https host=gitlab.com)"
expect "Azure DevOps keeps the URL's user part" $'username=sytac\npassword=az-token' \
  "$(helper get protocol=https host=dev.azure.com username=sytac path=sytac/p/_git/r)"
expect "Azure DevOps without a user part gets a placeholder" $'username=pat\npassword=az-token' \
  "$(helper get protocol=https host=dev.azure.com)"
expect "no protocol is taken as HTTPS" $'username=pat\npassword=az-token' \
  "$(helper get host=dev.azure.com)"

expect "silent for Azure DevOps without a token" "" \
  "$(AZ='' helper get protocol=https host=dev.azure.com)"
expect "silent for GitHub without a token" "" \
  "$(GH='' helper get protocol=https host=github.com)"
expect "silent over plain HTTP" "" "$(helper get protocol=http host=dev.azure.com)"
expect "silent for another host" "" "$(helper get protocol=https host=example.com)"
expect "silent for an old visualstudio.com host" "" \
  "$(helper get protocol=https host=sytac.visualstudio.com)"
for op in store erase; do
  expect "silent on $op" "" "$(helper "$op" protocol=https host=dev.azure.com password=x)"
done

exit $failed
