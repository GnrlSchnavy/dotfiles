# Hub overlay — CI is this machine's Docker

Loaded only on the hub (the always-on T3 Code pod): `nix/hub/default.nix`
appends this file to the global `CLAUDE.md`.

The hub runs unattended, so you run every test yourself and finish on a
verified result. It has no container engine: Testcontainers, `docker
compose` and other Docker-backed tests run in the repo's CI, which has one.
For those tests, CI is your test runner:

1. Run what works here first: compile, unit tests, lint.
2. Commit and push to a work branch. Pushing a work branch to run CI is
   standing permission on the hub; the default branch stays off-limits.
3. Wait for the pipeline of the commit you pushed (match its SHA): with the
   harness's CI tools when they cover the repo, otherwise `glab` (GitLab)
   or `gh` (GitHub).
4. Red: read the failed jobs' logs, fix, push again.
5. Done when that pipeline is green; report it with its link.

When a repo's CI doesn't run the tests you need on a branch push, say so
and propose the CI change.

## Sytac repos (Azure DevOps)

Sytac's own internal projects live in its Azure DevOps organization.

- Clone them with the HTTPS URL,
  `https://dev.azure.com/<org>/<project>/_git/<repo>`: git authenticates
  with the pod's Azure DevOps token. The SSH form
  (`git@ssh.dev.azure.com:v3/…`) fails at once, since the hub has no SSH.
- Commits there go out as Sytac (`yvan.stemmerik@sytac.io`), unsigned;
  everywhere else as personal.
- Push work branches as in any repo, but you can't read Azure Pipelines
  from the hub (the token covers code only, and there's no `az`): after
  pushing, say the pipeline needs checking in Azure DevOps instead of
  waiting for it.
- Every hub provider may work on Sytac code: a DeepSeek thread, or a
  delegation to Neon or Vibe, sends it to DeepInfra, Google or Mistral.
