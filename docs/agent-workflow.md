# Agent workflow

One planning workflow on every machine: **OpenSpec** decides what gets
built, **Matt Pocock's skills** decide how to work. Both are pinned in the
flake ([`nix/home/agent-workflow.nix`](../nix/home/agent-workflow.nix)), so
every machine runs the same versions and updates arrive as the weekly
flake-lock PR. The global `CLAUDE.md`
([`system/.claude/CLAUDE.md`](../system/.claude/CLAUDE.md), "Workflow")
tells Claude when to use which. It replaced the superpowers plugin and the
`/flow` commands (December 2026): four overlapping planning workflows had
started fighting each other.

See also: [Claude Code integration](claude-code.md) (the per-profile setup
this builds on) and [Client tooling](client-tooling.md) (per-client
project agents).

## The flow

```
idea ─► clarify ─► /openspec-propose ─► you approve ─► implement (tdd)
          │              │                                   │
   grilling or     openspec/changes/<name>/      openspec validate --strict
  /grill-with-docs  proposal.md, specs/,          + the repo's tests, lint
                    design.md, tasks.md                       │
                                              /openspec-archive-change ─► PR
```

- **Repos with `openspec/`**: anything beyond a small fix goes through this
  flow. Small fixes (a typo, a one-line bug, a config tweak) don't.
- **Personal repos without it**: Claude offers `openspec init --tools
  none`, which adds only the `openspec/` folder; the skills are already
  installed globally.
- **Client repos**: never get `openspec/` unless the team agreed. The
  skills are on the work Mac too, and OpenSpec's own skills never
  initialise a repo unasked.

## OpenSpec

The CLI comes from a `nixpkgs-unstable` flake input (stable 26.11 stays
on 2.0.0). Its skills are generated at build time by running `openspec init
--scope project --tools claude` in a scratch project with that same
package, so CLI and skills always match:

| Skill | What it does |
|---|---|
| `/openspec` | the router: plain-language requests, "where does this change stand" |
| `/openspec-explore` | think a problem through before proposing |
| `/openspec-propose` | creates `openspec/changes/<name>/` with proposal, spec deltas, design, tasks |
| `/openspec-update-change` | revise a change's planning artifacts |
| `/openspec-apply-change` | implement a change's tasks |
| `/openspec-sync-specs` | merge spec deltas into the main specs without archiving |
| `/openspec-archive-change` | finish: merge the deltas and move the change to `changes/archive/` |

Telemetry is off on every machine (`OPENSPEC_TELEMETRY=0`,
`DO_NOT_TRACK=1`, in the shell and in Claude's settings env).

## Matt Pocock's skills

Twelve of the 27 in [mattpocock/skills](https://github.com/mattpocock/skills),
from a pinned `mattpocock-skills` flake input:

| Skill | Started by | What it's for |
|---|---|---|
| `grilling` | Claude | interview the user about a plan until it's sharp |
| `/grill-with-docs` | you | the same, also growing `GLOSSARY.md` and ADRs (`docs/adr/`) |
| `tdd` | Claude | red → green, one vertical slice at a time |
| `diagnosing-bugs` | Claude | gated loop for hard bugs and performance regressions |
| `codebase-design` | Claude | vocabulary for deep modules and interfaces |
| `domain-modeling` | Claude | sharpen the glossary and ADRs |
| `prototype` | Claude | a throwaway prototype to answer a design question |
| `research` | Claude | a cited Markdown research file in the repo |
| `/improve-codebase-architecture` | you | find deepening opportunities, HTML report, then grill |
| `/handoff` | you | compact the session into a handoff doc for another agent |
| `/retro` | you | improvements to the agent's environment after a session |
| `writing-for-agents` | Claude | style guide `retro` uses |

"Claude" skills trigger on their description, which mostly matches how
*you* phrase things ("debug this", "test-first"); the Workflow rule in the
global `CLAUDE.md` is what makes Claude reach for them unprompted. "You"
skills have `disable-model-invocation: true`. Left out:
`to-spec`, `to-tickets`, `implement*`, `wayfinder` and `triage` (OpenSpec
covers them), `code-review` (the built-in `/code-review`), and the rest.

## Orchestrator mode (personal only)

The `orchestrate` skill
([`system/claude-personal/skills/orchestrate/`](../system/claude-personal/skills/orchestrate/SKILL.md)):
from a T3 Code thread, Claude plans and judges, Neon (Gemini via
Antigravity) does the work and Vibe (Mistral) reviews it, behind fixed
gates. It sends code to Google and Mistral, so only the personal profile
adds it. Neon and Vibe don't read `~/.claude/skills`; the orchestrator
hands them exact tasks and file paths (for OpenSpec, the change folder and
task numbers). Implementation steps also name the seams agreed with you
and point the executor at the `tdd` skill's file by absolute path, so it
builds test-first without loading the skill.

## Specialist agents

About 28 specialists (`typescript-pro`, `spring-boot-engineer`,
`kotlin-architect`, `react-specialist`, `sql-pro`, `test-automator`,
`code-reviewer`, `architect-reviewer`, … — see `/agents`) live in
`system/.claude/agents/`, linked to `~/.claude/agents` on every machine.
Claude dispatches one when a task needs deep domain expertise.

Their `tools:` lists leave out `Skill`, so a specialist can't load a skill
on demand; the ones that need one preload it with `skills:` in their
frontmatter. Those that write code (`java-architect`, `typescript-pro`,
`test-automator`, …) get `tdd`; `error-detective` and
`performance-monitor` get `diagnosing-bugs`; `architect-reviewer` gets
`codebase-design`. `tests/agents.sh` fails on a `skills:` entry that isn't
one of the Pocock skills above: Claude Code skips a missing one with only
a debug-log warning.

### Why tiers are aliases (isolation)

This is **load-bearing for client isolation**. Agent files only ever name an
alias (`model: opus` / `sonnet` / `haiku`), never a full provider model id.
Each machine maps the aliases to its own endpoint:

- personal (m5) → Anthropic's models via the Max login.
- work (`cc-work` / `cc-work-desktop`) → `ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU}_MODEL` =
  `claude-opus-5-5` / `claude-sonnet-5-5` / `claude-haiku-4-5`, all served by
  the TechNL gateway (set in the `settings.json` env by
  [`nix/profiles/work/claude.nix`](../nix/profiles/work/claude.nix), so CLI and
  desktop sessions both get them; `/model` can still pick other gateway ids).

Every request on the work Mac — main session or subagent, whatever the
tier — goes to the session's `ANTHROPIC_BASE_URL`, so an alias can't route
client work elsewhere. Hard-coding a full model id in an agent file would
bypass the per-machine mapping — don't. `tests/agents.sh` fails on one.

### Verifying which model an agent actually used

Don't infer a subagent's model from the session's own model. Check it:

- **Interactively:** `/status` shows the session's model and endpoint.
- **Headless (ground truth per model):** run a prompt that dispatches an
  agent and read `modelUsage` from the JSON result:

  ```bash
  cc-work -p "use the code-reviewer subagent on the last commit" \
    --output-format json | jq '.modelUsage | keys'
  ```

  Under `cc-work` the ids are the TechNL ones, confirming the alias mapping.

## Where everything lives

| Piece | Path |
|---|---|
| OpenSpec CLI + skills, Pocock skills, telemetry off | [`nix/home/agent-workflow.nix`](../nix/home/agent-workflow.nix) |
| When to use which (every machine) | [`system/.claude/CLAUDE.md`](../system/.claude/CLAUDE.md), "Workflow" |
| `orchestrate` (personal) | `system/claude-personal/skills/`, added by [`nix/profiles/personal/claude.nix`](../nix/profiles/personal/claude.nix) |
| Specialist agents | `system/.claude/agents/` |
| `~/.claude/skills` assembly (`dotfiles.claude.skills`) | [`nix/home/claude-code.nix`](../nix/home/claude-code.nix) |
| Work alias → model mapping | [`nix/profiles/work/claude.nix`](../nix/profiles/work/claude.nix) |

## Extending it

- **Add a Pocock skill:** add its `engineering/…` or `productivity/…` path
  to `pocock` in `agent-workflow.nix`, and any skill it calls by name. A
  path upstream renamed fails the build.
- **More OpenSpec skills** (`new`, `continue`, `ff`, `verify`, …): these
  are OpenSpec's expanded workflows; the `openspecSkills` derivation
  generates only the core profile today.
- **A personal-only skill:** a folder under `system/claude-personal/skills/`.
  For every machine, add a directory to `dotfiles.claude.skills` from a
  shared module. Two skills with one name fail the build.
- **Add a specialist:** drop `system/.claude/agents/<name>.md` (frontmatter
  `name`, `description`, `tools`, optional `model:` alias, optional
  `skills:` list of Pocock skills to preload), `git add`,
  rebuild.
- **Add a command:** drop `system/.claude/commands/<name>.md` (frontmatter:
  `description`, optional `argument-hint`; body is the prompt, `$ARGUMENTS` is
  substituted), `git add`, rebuild. Avoid names of built-in commands.
