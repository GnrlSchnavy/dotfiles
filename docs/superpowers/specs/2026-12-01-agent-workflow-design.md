# One agent workflow: OpenSpec + Pocock skills (design)

Approved in conversation on 2026-12-01. Project 1 of the AI-pipeline plan;
project 2 (an always-on T3 hub pod on the k3s cluster) reuses what this
builds.

## Intent

Replace four overlapping planning workflows (superpowers, `/flow`, ad-hoc
orchestrator prose, nothing) with one, the same on every machine:
**OpenSpec decides what gets built** (proposal, spec deltas, tasks — plain
Markdown in git, readable by every model), **a selection of Matt Pocock's
skills decides how to work** (interviewing, test-first, debugging, domain
language). Pinned in the flake, so every machine runs the same versions and
updates arrive as reviewable flake-lock PRs.

## Goals

- OpenSpec 2.x CLI and its core skills on every host (m5, work, and later
  the hub).
- Pocock skills on every host: `grill-with-docs`, `grilling`, `tdd`,
  `diagnosing-bugs`, `improve-codebase-architecture`, `codebase-design`,
  `domain-modeling`, `prototype`, `handoff`, `retro`, `research`, and
  `writing-for-agents` (which `retro` calls).
- A short **Workflow** section in the global CLAUDE.md that says when to use
  which (several Pocock skills only trigger on the user's phrasing, and four
  are user-invoked only).
- Retire superpowers (m5) and `/flow` (both Macs).
- Orchestrator mode (Neon does the work, Vibe reviews) becomes one skill with
  fixed gates, **m5 only**.
- OpenSpec telemetry off on every host.

## Non-goals

- The T3 hub (project 2).
- Pinning the agent CLIs T3 installs itself (Vibe via the ACP registry,
  Antigravity) — needs a separate look at how T3 resolves them.
- Updating `AGENTS.md` in forge and template-flux to point at the new
  orchestrator skill — follow-ups in those repos.
- Backfilling specs in existing repos.

## Anti-goals

- Skills that update themselves outside the flake (plugins, `openspec init
  --scope global`, `npx skills`).
- Orchestrator mode on the work Mac: it would send client code to Gemini and
  Mistral.
- An `openspec/` folder added to a client repo without the team agreeing.

## Constraints

- `~/.claude/skills` is a home-manager link; on m5 it is the vault skills
  derivation (`nix/profiles/personal/vault.nix`). It must become one
  directory holding the shared skills plus, on m5, the vault skills.
- The pinned nixpkgs (26.05) packages OpenSpec 1.4.1; the skills workflow
  needs 2.x (2.2.0 in nixpkgs master).
- Hard rule 5: shared config in `nix/home/`, role config in profiles.

## Approaches

1. **Pinned flake inputs, selected skills linked by home-manager** (chosen).
   Deterministic, cherry-picked, updated by the weekly flake-lock PR.
2. Plugins / `openspec init --scope global` — least work, but self-updating,
   all 27 Pocock skills, and a global install can't write into the
   read-only `~/.claude/skills` on m5.
3. Per-repo installs only — every repo updated by hand, and the skills land
   in client repos.

## Decided

- **OpenSpec CLI** from a `nixpkgs-unstable` flake input (only this package),
  on every host. `OPENSPEC_TELEMETRY=0` and `DO_NOT_TRACK=1` in the shell
  environment.
- **OpenSpec skills** generated at build time: a derivation runs `openspec
  init --scope project --tools claude` in a scratch repo and keeps the seven
  generated skills (`openspec`, `-propose`, `-apply-change`,
  `-archive-change`, `-explore`, `-update-change`, `-sync-specs`). They are
  project-agnostic (they locate the root with `openspec context`) and never
  initialise a repo on their own. Repos adopt OpenSpec with `openspec init
  --tools none`, which writes only `openspec/` — the skills stay global.
- **Pocock skills** from a `mattpocock/skills` flake input (`flake = false`),
  the twelve above, copied as-is. None depends on
  `setup-matt-pocock-skills`; `domain-modeling` and `grill-with-docs` create
  `GLOSSARY.md` / `docs/adr/` when needed. Cross-references stay inside the
  set (`grill-with-docs` → `grilling` + `domain-modeling`,
  `improve-codebase-architecture` → `codebase-design`, `retro` →
  `writing-for-agents`); `tdd` points at a `code-review` skill, which
  resolves to the built-in one.
- **OpenSpec moves from Homebrew to Nix**: the `openspec` brew in
  `nix/profiles/dev/homebrew.nix` goes (zap uninstalls it), so the CLI and
  the skills always come from the same build.
- **Skills plumbing**: a `dotfiles.claude.skills` option (list of skill
  directories) in `nix/home/claude-code.nix`; one derivation links them all
  into `~/.claude/skills`. The workflow module adds OpenSpec's and Pocock's;
  `vault.nix` adds the vault skills instead of owning the whole directory.
- **Workflow rule** in `system/.claude/CLAUDE.md` (every host): in a repo
  with `openspec/`, non-trivial changes go interview → `/openspec-propose`
  → implement test-first → `openspec validate --strict` → archive; hard bugs
  go through `diagnosing-bugs`. In a personal repo without `openspec/`,
  offer `openspec init --tools none`; in a client repo, never add it
  unasked.
- **Orchestrator skill** (`orchestrate`, m5 only, from the dotfiles
  CLAUDE.md section it replaces): gates are approve → Neon applies →
  `openspec validate --strict` + the repo's tests and lint → Vibe reviews
  against the spec scenarios → archive → PR.
- **Retire**: superpowers set to `false` in `personal/claude.nix`; the
  `/flow*` commands and the planner, architect, developer, reviewer and
  closer agents removed; docs and tests updated. The ~28 specialist agents
  and `/search-web` stay.

## Left to the builder

- Module layout and names, as long as hard rule 5 holds.
- How the skills derivation is assembled (copy vs symlink farm).
- Test and CI smoke-check additions.

## Done when

`nix flake check` (CI) and `tests/run.sh` pass; both fresh-install CI jobs
pass with smoke checks for the new skills; on m5 after a rebuild,
`openspec --version` prints 2.x and a new Claude session lists the OpenSpec
and Pocock skills and no `/flow`.
