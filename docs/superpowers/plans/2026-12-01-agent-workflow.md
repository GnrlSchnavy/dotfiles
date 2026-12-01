# One agent workflow (OpenSpec + Pocock skills) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every host gets OpenSpec 2.x plus twelve of Matt Pocock's skills,
pinned in the flake, with a global Workflow rule; superpowers and `/flow`
are retired; orchestrator mode becomes an m5-only skill.

**Architecture:** A new `dotfiles.claude.skills` option (list of skill
directories) in `nix/home/claude-code.nix` builds `~/.claude/skills` from
every contributor. A new shared module `nix/home/agent-workflow.nix`
contributes OpenSpec's generated skills and the Pocock selection and installs
the OpenSpec CLI from a `nixpkgs-unstable` input. Personal-only content
(vault skills, the `orchestrate` skill) is contributed by the personal
profile.

**Tech Stack:** Nix flakes, nix-darwin, home-manager, bash tests, GitHub
Actions smoke checks.

**Spec:** `docs/superpowers/specs/2026-12-01-agent-workflow-design.md`

## Global Constraints

- Shared config in `nix/home/`, role config in `nix/profiles/<role>/` (hard rule 5).
- `git add` every new file before any Nix evaluation (hard rule 1).
- OpenSpec CLI and its skills come from the same `nixpkgs-unstable` build; no `openspec` brew.
- Pocock skills: exactly `engineering/{grill-with-docs,improve-codebase-architecture,tdd,diagnosing-bugs,codebase-design,domain-modeling,prototype,research,retro}` and `productivity/{grilling,handoff,writing-for-agents}`.
- `OPENSPEC_TELEMETRY=0` and `DO_NOT_TRACK=1` on every host.
- The `orchestrate` skill and the vault skills never reach the work Mac.
- The local Nix daemon is unreachable from the Claude sandbox: evaluate with a private store (`--store /private/tmp/claude-501/nixstore`, `XDG_CACHE_HOME=$TMPDIR/xdg-cache`); real builds are verified by CI's fresh-install jobs.

## Review Focus

- Two skill sources with the same skill name → the build must fail, not silently pick one (Task 1 test).
- `grep -rq '@VAULT@' ~/.claude/skills/` must still see inside the vault skills (copies, not symlinks) (Task 1).
- `openspec init` in the build trying to reach the network or a TTY → build must not hang (Task 2: CI, OPEN_SPEC_INTERACTIVE=0).
- A Pocock skill renamed or moved upstream on a flake-lock bump → build fails with the missing path (Task 2: `cp` under `set -e`).
- The work host evaluating with an empty personal contribution → `~/.claude/skills` still exists with the shared skills (Task 5 smoke check).

---

### Task 1: `dotfiles.claude.skills` plumbing

**Files:**
- Modify: `nix/home/claude-code.nix` (option + `home.file.".claude/skills"`)
- Modify: `nix/profiles/personal/vault.nix` (contribute instead of owning the dir)
- Modify: `docs/claude-code.md` (shared plumbing paragraph), `docs/architecture.md` (map comment for claude-code.nix)

**Interfaces:**
- Produces: `options.dotfiles.claude.skills : listOf (either package path)`, default `[ ]` — each entry is a directory whose subdirectories are skills; all are copied (`cp -rL`) into one store dir linked at `~/.claude/skills`; a duplicate name fails the build with `skill <name> is in two sources`.

- [ ] **Step 1:** Add the option and a `skillsDir` runCommand in `claude-code.nix`; link it with `home.file.".claude/skills" = lib.mkIf (cfg.skills != [ ]) { source = skillsDir; };`. Interpolate entries (`"${p}"`) so path literals land in the store.
- [ ] **Step 2:** In `vault.nix` replace `home.file.".claude/skills".source = skills;` with `dotfiles.claude.skills = [ skills ];`.
- [ ] **Step 3:** Test the copy script outside Nix: two scratch source dirs, one sharing a name → exit 1 with the duplicate message; distinct names → both copied as real directories.
- [ ] **Step 4:** Evaluate: `nix eval --json .#darwinConfigurations.m5.config.home-manager.users.yvan.home.file.".claude/skills".source` returns a store path; for `work` the attribute is absent (until Task 2).
- [ ] **Step 5:** Commit `claude: ~/.claude/skills is built from every contributor`.

### Task 2: OpenSpec + Pocock skills on every host

**Files:**
- Modify: `nix/flake.nix` (inputs `nixpkgs-unstable`, `mattpocock-skills` with `flake = false`), `nix/flake.lock`
- Create: `nix/home/agent-workflow.nix`; Modify: `nix/home/default.nix` (import)
- Modify: `nix/profiles/dev/homebrew.nix` (drop the `openspec` brew)
- Modify: `docs/architecture.md` (map: new module, flake inputs, dev brews), `docs/packages.md`, `docs/profiles.md` (brew table row, shared plumbing)

**Interfaces:**
- Consumes: `dotfiles.claude.skills` (Task 1), `inputs` (extraSpecialArgs).
- Produces: `openspec` on PATH; skills `openspec`, `openspec-propose`, `openspec-apply-change`, `openspec-archive-change`, `openspec-explore`, `openspec-update-change`, `openspec-sync-specs` and the twelve Pocock skills in `~/.claude/skills`.

- [ ] **Step 1:** Add the two inputs; `nix flake lock` (private store) adds only them — `git diff nix/flake.lock` shows no other input moved.
- [ ] **Step 2:** Write `agent-workflow.nix`: `openspec` from `inputs.nixpkgs-unstable.legacyPackages.<system>`; `openspecSkills` runCommand running `openspec init --scope project --tools claude --no-animation .` in `$TMPDIR/project` with `HOME=$TMPDIR CI=1 OPENSPEC_TELEMETRY=0 DO_NOT_TRACK=1 OPEN_SPEC_INTERACTIVE=0`, copying `.agents/skills/openspec*` (dereferenced) and failing if any of the seven is missing; `pocockSkills` runCommand copying the twelve paths; `home.packages`, `home.sessionVariables` and `dotfiles.claude.settings.env` for the two telemetry variables.
- [ ] **Step 3:** Dry-run both build scripts outside Nix: the init script with the installed openspec 2.2.0 → seven skill dirs, no `.openspec-target`; the Pocock script against the downloaded tarball → twelve dirs.
- [ ] **Step 4:** Remove the `openspec` brew; evaluate both hosts' `home.packages` names include `openspec-2.2.0`.
- [ ] **Step 5:** Docs + commit `claude: OpenSpec and Pocock skills on every host`.

### Task 3: Workflow rule in the global CLAUDE.md

**Files:** Modify `system/.claude/CLAUDE.md` (new `## Workflow` section).

- [ ] **Step 1:** Add the section: OpenSpec repos → interview (`grilling`; `/grill-with-docs` when the glossary/ADRs should grow) → `/openspec-propose` → tasks test-first (`tdd`) → `openspec validate --strict` + the repo's tests and lint → `/openspec-archive-change`; small fixes need no proposal; hard bugs → `diagnosing-bugs`; personal repo without `openspec/` → offer `openspec init --tools none`; client repo → never unless the user says the team agreed.
- [ ] **Step 2:** `tests/run.sh` passes; commit `claude: global Workflow rule for OpenSpec and the Pocock skills`.

### Task 4: `orchestrate` skill (m5 only)

**Files:**
- Create: `system/claude-personal/skills/orchestrate/SKILL.md` (from `CLAUDE.md`'s Orchestrator section plus the gates)
- Modify: `nix/profiles/personal/claude.nix` (`dotfiles.claude.skills = [ ../../../system/claude-personal/skills ];`)
- Modify: `CLAUDE.md` (section → pointer; Where-things-live rows), `tests/skills.sh` (also scan `system/claude-personal/skills`), `docs/architecture.md` (repo-root sources)

- [ ] **Step 1:** Extend `tests/skills.sh`; run it — `ok    skills: orchestrate` appears.
- [ ] **Step 2:** Write the skill (frontmatter `name: orchestrate`, a description that triggers on "orchestrate", no `allowed-tools`); gates: approve proposal → Neon applies tasks → `openspec validate --strict` + tests + lint (exit codes) → Vibe reviews against the spec scenarios → archive → PR.
- [ ] **Step 3:** Evaluate: m5's skills list has two personal entries; commit `claude: orchestrator mode is a personal skill`.

### Task 5: Retire superpowers and `/flow`; docs; CI smoke checks

**Files:**
- Modify: `nix/profiles/personal/claude.nix` (`"superpowers@claude-plugins-official" = false;`)
- Delete: `system/.claude/commands/flow{,-plan,-review,-close}.md`, `system/.claude/agents/{planner,architect,developer,reviewer,closer}.md`
- Modify: `docs/agent-workflow.md` (rewrite around the new workflow; keep specialists, aliases, model verification), `docs/claude-code.md` (Agent workflow section), `docs/profiles.md`, `docs/README.md`, `docs/client-tooling.md`, `system/.claude/README.md`
- Modify: `.github/workflows/check.yml` (smoke checks)

- [ ] **Step 1:** Add smoke checks: shared — `openspec --version` starts with `2.`; `~/.claude/skills/{openspec,openspec-propose,openspec-apply-change,openspec-archive-change,grilling,grill-with-docs,tdd,diagnosing-bugs,writing-for-agents}/SKILL.md` exist; `~/.claude/commands/flow.md` absent. ci — `orchestrate` and `vault-today` skills present, superpowers `false`. ci-work — `orchestrate` and `vault-today` absent.
- [ ] **Step 2:** Make the removals and the doc changes; `tests/run.sh` (agents, docs, skills) passes; `scripts/lint.sh` passes.
- [ ] **Step 3:** `nix flake check --no-build` (private store) passes; commit `claude: retire superpowers and /flow`.
- [ ] **Step 4:** Push, open the PR, CI green (both fresh-install jobs).
