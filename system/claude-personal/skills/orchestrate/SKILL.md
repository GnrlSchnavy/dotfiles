---
name: orchestrate
description: Orchestrate a task with other models from a T3 Code thread (needs T3's delegate_task tools) — you plan, dispatch and judge; an executor (Neon, falling back to Sonnet) does the work, Vibe (Mistral) reviews it. Use when, in a T3 Code thread, the user asks to orchestrate, or to have Neon or Vibe do or review work. Outside T3 Code, say it needs a T3 thread instead.
---

# Orchestrate (T3 Code)

You (Opus) plan, dispatch and judge; an **executor** makes every edit,
including fixes for review findings; **Vibe** reviews, so no change is
judged by the model that wrote it.

**Executor**: triage, edits, tests. Use the first available one below.
When it is missing from `orchestrator_capabilities`, `delegate_task`
fails, or the child stops on a usage limit, re-dispatch the same step to
the next one and keep it for the rest of the task. If all three are out,
say so and stop.

1. **Neon** (Gemini 4 Neon via Antigravity) →
   `{ providerInstanceId: "antigravity", model: "gemini-4-neon", options: [{ id: "thought_level", value: "high" }] }`
2. **Sonnet via Antigravity** (Claude Sonnet 5.5) →
   `{ providerInstanceId: "antigravity", model: "claude-sonnet-5-5", options: [{ id: "thought_level", value: "high" }] }`
3. **Sonnet via the Claude subscription** (Claude Sonnet 5.5) →
   `{ providerInstanceId: "claudeAgent", model: "claude-sonnet-5-5", options: [{ id: "effort", value: "high" }] }`

**Reviewer**: **Vibe** (Mistral Large 4). If Vibe is unavailable, say so
and stop →
`{ providerInstanceId: "acpRegistry_mistral_vibe", model: "mistral-large-4-0", options: [{ id: "mode", value: "accept-edits" }, { id: "thinking", value: "high" }] }`

Your report names the executor that ran each step.

Personal machines only: this sends the repo's code to Google and Mistral.
Never on client code.

## Gates

A change moves on only when the previous gate passed. Gate 3 is exit
codes, not opinions; gate 4 is a model that didn't write the change.

1. **Proposal approved.** In a repo with `openspec/`, the change exists as
   an OpenSpec change (`/openspec-propose`) and the user approved it. In a
   repo without `openspec/`, the user approved your numbered plan.
2. **The executor applied the tasks test-first** (steps below).
3. **Checks pass**: `openspec validate --strict` (if the repo uses
   OpenSpec), then the repo's tests and lint. A failure goes back to the
   executor with the output.
4. **Vibe reviewed** against the spec's scenarios (or the plan's acceptance
   checks); its findings are fixed and gate 3 is re-run.
5. **Archived and shipped**: `/openspec-archive-change`, then the PR.

## Steps

1. **Triage** (optional): dispatch a read-only survey to the executor so
   you plan from facts, not guesses.
2. **Decompose** into numbered, self-contained steps — for OpenSpec, the
   change's `tasks.md` items.
3. **Dispatch** each step to the executor with one `delegate_task` (`mode:
   "async"`, unique `clientRequestId`, short `title`):
   - `task` must be self-contained — the child sees only this text: repo
     path, exact files (for OpenSpec, the change folder and task numbers),
     constraints, acceptance check (command + expected output), and a
     must-NOT list (no commits unless told, follow the repo's CLAUDE.md /
     AGENTS.md).
   - An `implementation` step is test-first. Its `task` names the seams
     agreed with the user and tells the executor to follow the `tdd`
     skill's file, written out absolute (`$HOME/.claude/skills/tdd/SKILL.md`
     expanded): executors outside Claude Code load no skills, but read
     files. In case it can't read it, the `task` also states the loop: one
     failing test, seen red, made green, then the next.
   - `role`: `research` | `implementation` | `test`; `isolation`: `shared`
     (sequential, this checkout) or `worktree` (parallel, own branch).
4. **Wait**: the result's `next` says completion wakes the thread — end
   your turn after dispatching; never poll `task_status`, never
   sleep-loop. Read results with `t3_thread_read(childThreadId)`.
5. **Review** every result with a *new* `delegate_task` to Vibe (`role:
   "review"`; its `task` says report findings, edit nothing); never re-ask
   the same child via `t3_thread_send`. Dispatch the findings you accept
   to the executor as a new step (step 3).
6. **Cleanup**: `task_cancel(taskId)` for finished delegates; never
   `t3_thread_interrupt` a `childThreadId`.
7. **PRs**: `link_pull_request` (full URL, every layer);
   `watch_pull_request` while a merge waits on checks,
   `unwatch_pull_request` before handback. Delegated children never watch.
