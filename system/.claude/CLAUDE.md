# Global instructions (personal baseline)

These rules apply to **every** Claude Code session (`~/.claude`). Project
`CLAUDE.md` files stack on top.

## Working style

- Verify premises against real source before acting; don't assume. If something
  is unverified, say so plainly rather than presenting a guess as fact.
- Don't give up early. When a first approach fails, dig into the actual cause.
- When you have enough to act, act — don't narrate options you won't take.
- Report outcomes honestly: if a step was skipped or a test failed, say so.

## Code

- Match the surrounding code: its naming, structure, comment density, and idiom.
  Read neighbouring files before adding new patterns.
- Prefer the smallest change that solves the problem. Don't refactor unrelated
  code in passing.
- No secrets in files — API keys, tokens, internal hostnames, private
  identifiers. Secrets are resolved at runtime (e.g. `pass-cli`), never written.

## Workflow

One planning workflow everywhere: **OpenSpec** decides what gets built,
Matt Pocock's skills decide how to work. All are installed globally.

- In a repo with `openspec/`, anything beyond a small fix goes through
  OpenSpec: clarify first (the `grilling` skill; suggest `/grill-with-docs`
  when the repo keeps a `GLOSSARY.md` or ADRs), then `/openspec-propose`,
  implement its tasks, run `openspec validate --strict` plus the repo's
  tests and lint, then `/openspec-archive-change`. Wait for the user to
  approve the proposal before implementing.
- Small fixes (a typo, a one-line bug, a config tweak) need no proposal.
- Build anything beyond a small fix test-first (`tdd`), with or without
  OpenSpec. A subagent or delegate you have build gets the seams agreed
  with the user in its prompt: it can't ask them.
- Hard bugs, flaky tests and performance regressions: `diagnosing-bugs`.
  Module interfaces and domain names: `codebase-design`, `domain-modeling`.
- A personal repo without `openspec/`: before a non-trivial change, offer
  `openspec init --tools none` (it adds only the `openspec/` folder; the
  skills are already installed). A client repo: never add `openspec/`
  unless the user says the team agreed.

## Environment

- This machine is managed declaratively via **nix-darwin / home-manager**
  (`~/.dotfiles`). Prefer declarative Nix modules over imperative install
  commands. Flakes only see git-tracked files — `git add` new files before a
  rebuild.
- Default toolchain assumptions: Java and Node via mise (per-project
  `.java-version` / `.nvmrc` / `mise.toml`), Kubernetes via kubectl. Python
  is **not** centrally managed (no pyenv).

## Privacy

- Strong self-hosting / privacy bent: prefer fully-local or sanctioned-channel
  paths over sending data to third-party providers. When a task could exfiltrate
  data to an external service, flag it before doing it.
