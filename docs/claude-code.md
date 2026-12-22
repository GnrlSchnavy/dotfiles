# Claude Code integration

Each Mac has **one** Claude Code setup, in plain `~/.claude`. What it
talks to depends on the host's profile ([`nix/profiles/`](../nix/profiles/README.md)):

| Profile | Host | Inference | Start it with | codemem lane |
|---|---|---|---|---|
| `personal` | `m5` | Claude Max login | the desktop app, T3 Code, or plain `claude` | `~/.codemem/personal/` |
| `work` | `work` | the TechNL gateway, via DevAI CLI | `cc-work` (terminal) or `cc-work-desktop` (desktop app in gateway mode) | `~/.codemem/work/` |

Client (Ahold) work happens only on the client-issued `work` Mac, so
client content never meets the personal Max login: the separation is the
machine, not config on a shared one.

## Shared plumbing

[`nix/home/claude-code.nix`](../nix/home/claude-code.nix), on every
host. It links the static files and declares three options the
profiles set:

- `dotfiles.claude.settings` — keys Nix owns in
  `~/.claude/settings.json`, grouped by how they merge (`env`, `union`,
  `hooks`, `default`, `set`; see [Settings merge](#settings-merge)).
- `dotfiles.claude.instructions` — files appended, in order, to the
  global `~/.claude/CLAUDE.md`.
- `dotfiles.claude.skills` — directories of skills, copied together into
  `~/.claude/skills`. Copies rather than links, so `grep -r` sees inside
  them; a skill name two contributors share fails the build.

Read-only symlinks, recreated on every rebuild:

| Path | Source | Set by |
|---|---|---|
| `~/.claude/CLAUDE.md` | `system/.claude/CLAUDE.md` + `dotfiles.claude.instructions` | `claude-code.nix` |
| `~/.claude/README.md` | `system/.claude/README.md` | `claude-code.nix` |
| `~/.claude/agents`, `commands` | `system/.claude/{agents,commands}/` | `claude-code.nix` |
| `~/.claude/skills` | every `dotfiles.claude.skills` entry | `claude-code.nix` |
| `~/.claude/hooks` | `system/claude-work/hooks/` | `profiles/work/claude.nix` |

To change one: edit the source in the repo, `git add`, rebuild. Files
inside the linked directories are read-only at `~/.claude/`.

### Settings merge

`~/.claude/settings.json` is rewritten by Claude Code at runtime (plugin
toggles, effort level, …), so it **must not** be a Nix-store symlink.
The repo keeps a reference snapshot, `system/.claude/settings.json`, and
the `claudeSettings` activation step merges **only the owned keys** into
the live file:

- `env` — owned keys overwrite; other env keys are kept, and a key Nix
  stops owning is removed on the next rebuild (the last owned set is in
  `.nix-owned.json` next to the settings file);
- `union` — every owned list gets its missing entries appended (sandbox
  paths, domains, sockets); your own entries are kept. Entries Nix stops
  owning are **not** removed — delete them in `/sandbox` or the file;
- `hooks` — hook entries whose command lives under `~/.claude/hooks/`
  are replaced; other hooks (plugins, your own) are kept, even in the
  same matcher group;
- `default` — written only where absent (so `/model` etc. keep working);
- `set` — always written, objects merged into what's there
  (`enabledPlugins`, forced sandbox flags, the sandbox's write paths and
  sockets);
- `replace` — a list of `{ path, value }`: the value at that path is
  written outright, so keys it no longer has don't linger (codemem's
  marketplace).

A missing file starts from the snapshot, so a fresh machine needs no
manual step. A file that isn't valid JSON is moved to
`settings.json.invalid-<time>` and rebuilt from the snapshot, with a
warning, instead of failing the rebuild. The merge is
[`system/bin/merge-claude-settings.sh`](../system/bin/merge-claude-settings.sh);
[`tests/merge.sh`](../tests/merge.sh) covers it.

Manual re-seed (then rebuild to merge the owned keys back in):

```bash
cp ~/.dotfiles/system/.claude/settings.json ~/.claude/settings.json
```

To refresh the snapshot after changing settings in the app, copy the
runtime file back and strip the owned keys (`env`, `hooks`, `sandbox`,
`enabledPlugins`, …). Everything else under `~/.claude/` (transcripts,
session state, plugin caches) is deliberately unmanaged.

**Plugins** are declared in the profiles (`enabledPlugins`, plus
codemem's marketplace from `codemem.nix`); Claude Code fetches any it
doesn't have when an interactive session starts. `false` disables one;
a `/plugin` toggle on a declared plugin lasts until the next rebuild.
`codemem-setup` installs codemem right away, for a machine that has only
run `claude -p`.

### Secrets Claude can't read

`claude-code.nix` denies, on every host, reading what Claude never needs
(`union`, so your own deny rules stay):

| Path | Read tool, Grep, Glob | Bash sandbox |
|---|---|---|
| `~/.dotfiles-backups`, `~/.codemem`, `~/.zsh_history` | denied | denied |
| `~/.ssh`, `~/.kube`, `~/.m2/settings.xml`, `~/.docker/config.json` | denied | readable: sandboxed git, kubectl and builds need them |
| `.env`, `.env.local`, `.env.*.local` (any folder) | denied | readable |

`.env.example` and committed `.env.<mode>` files stay readable. Outside
the sandbox (an unsandboxed Bash command on the work Mac) only the Read
tool rules apply.

### Git push/pull from the sandbox

[`nix/home/sandbox-git.nix`](../nix/home/sandbox-git.nix), on every
host, lets Claude `git push`, `pull` and `fetch` over SSH. Two things
stop plain `ssh` in the sandbox:

- **No route out.** Sandboxed commands have no DNS and only reach the
  sandbox proxy. The sandbox sets its own `GIT_SSH_COMMAND` (`nc -X 5`
  to its SOCKS port) without credentials, so the proxy refuses it, and
  it overwrites any `GIT_SSH_COMMAND` from the settings env. So a
  `git()` shell function (reaching Bash through the shell snapshot)
  sets `GIT_SSH_COMMAND` per call to `claude-git-ssh`
  ([`system/bin/claude-git-ssh.sh`](../system/bin/claude-git-ssh.sh))
  when `$SANDBOX_RUNTIME` is set. That adds a `ProxyCommand` tunnelling
  through the HTTP proxy with `ncat`, using the per-command credentials
  in `$HTTP_PROXY` and `127.0.0.1` (the proxy refuses `localhost`).
  Outside the sandbox `git` is untouched. Only `git` typed in Bash gets
  this, not a git run from inside another program.
- **Only fixed-path sockets, git keys only.** The sandbox allows unix
  sockets by path. It gets the agent git signs through
  (`dotfiles.ssh.signingSocket`, [docs/ssh.md](ssh.md)), which
  `~/.ssh/config` already uses for the git hosts. On m5 that's the git
  agent (`~/.ssh/proton-pass-git-agent.sock`, vault `SSH-git`); the
  homelab key's agent isn't allowed. On the work Mac it's the one agent
  (`~/.ssh/proton-pass-agent.sock`, vault `SSH-work`), which holds only
  the two GitHub keys. The socket list is owned outright (`set`), so a
  rebuild removes any socket the config no longer names. No key files,
  no passphrases.
- **No `~/.ssh`.** The sandbox can't read `~/.ssh` (config, known_hosts,
  the `.pub` files), so `claude-git-ssh` runs `ssh -F` with a config
  from the store: the hosts that agent serves (aliases such as
  `github-personal` included), their public keys from the repo, and
  GitHub's and GitLab's pinned host keys (`StrictHostKeyChecking yes`).

Check it from a session with `SSH_AUTH_SOCK=<that socket> ssh-add -l`
and `git ls-remote origin`. Not covered: HTTPS remotes; `git.nix`
rewrites `https://github.com` to SSH anyway. `gh` and `glab` work on
the personal profile ([Bash sandbox](#bash-sandbox)).

The trade-off: sandboxed commands can use the agent's keys (m5: GitHub
and GitLab; work: GitHub work and personal) for any SSH host the
allowlist lets through (`github.com`; on m5 also `gitlab.com`), push to
any repo those keys can write to, and sign commits; on m5, through `gh`
and `glab`, they can do whatever those logins can, merging PRs and
deleting repos included. These dotfiles'
`master` is protected by a ruleset (PR + green CI), and `update.sh` shows
pulled commits before applying them as root.

## Personal profile

[`nix/profiles/personal/claude.nix`](../nix/profiles/personal/claude.nix):
Claude Max, every Bash command sandboxed, the declared plugins, and
codemem extracting via Max.

### Bash sandbox

macOS Seatbelt, forced on every rebuild: `sandbox.enabled` and
`allowUnsandboxedCommands: false` (a failed command can't be retried
outside the sandbox, so the boundary holds in auto mode too); toggling
them off in `/sandbox` lasts until the next rebuild. Bash prompts stay
as they were (`autoAllowBashIfSandboxed: false`, only written when
unset).

Sandboxed commands can write only to the project folder, `$TMPDIR`,
`~/.cache/claude-sandbox`, `~/projects/template-flux` (the homelab's
GitOps repo), `~/projects/t3-hub` (the hub's image repo) and
`~/.dotfiles` (this repo, for the hub's home-manager config), all edited
from other projects' sessions, and reach without
asking only Maven Central, Gradle, npm, the k3s API, the Cloudflare API, `github.com`,
`api.github.com` and `gitlab.com` (other hosts prompt per domain). Builds in the sandbox get their own npm,
Gradle and Maven caches there (`~/.zshenv` sets `npm_config_cache`,
`GRADLE_USER_HOME`, `MAVEN_USER_HOME` and `maven.repo.local` when
`$SANDBOX_RUNTIME` is set): code the sandbox drops into `~/.m2`,
`~/.gradle` or `~/.npm` would later run outside it, in your own builds,
IntelliJ or codemem's `npx`. `~/.m2/settings.xml` and `~/.npmrc` are
still read; `~/.gradle/gradle.properties` isn't. Add domains in
`claude.nix` (`union.sandbox.network.allowedDomains`) or in `/sandbox` —
your own entries survive rebuilds. Write paths and unix sockets are
owned by `claude.nix` (`set`): a `/sandbox` change to them lasts until
the next rebuild. The Docker socket ([below](#docker-colima)) and the git
SSH agent's are the only unix sockets allowed; `network.allowLocalBinding: true` lets tests reach a
container's published ports on `localhost` (otherwise Seatbelt only
allows the sandbox proxy there). `gh` and `glab` work with the tokens
they already hold. They are Go, which verifies TLS through macOS's
trustd, and Seatbelt blocks that (`x509: OSStatus -26276`), so
`sandbox.enableWeakerNetworkIsolation: true` opens
`com.apple.trustd.agent` to sandboxed commands: a narrow exfiltration
path by Claude Code's own account. Not `sandbox.excludedCommands`
instead: `gh alias set --shell` and extensions would then run arbitrary
code fully unsandboxed.

Commits in this repo run the lint pre-commit hook, which normally gets
its tools from `nix develop` — unreachable from the sandbox (no Nix
daemon socket). So `claude-code.nix` sets `DOTFILES_LINT_PATH` to the
same tools (`nix/lint-tools.nix`) on every host, and `.githooks/pre-commit`
puts them on `PATH` when `$SANDBOX_RUNTIME` is set: Claude's commits get
the full lint, gitleaks on the staged changes included, before anything
is pushed to this public repo. Without the variable (a session older than
the rebuild) the hook refuses the commit; start a new session.

### Orchestrate skill

`system/claude-personal/skills/orchestrate/`, added to
`dotfiles.claude.skills` by `profiles/personal/claude.nix`. When you ask
Claude to orchestrate a task from a T3 Code thread, it plans and judges
while Neon (Gemini via Antigravity) does the work and Vibe (Mistral)
reviews it, behind fixed gates (approved proposal → Neon → `openspec
validate --strict` + tests + lint → Vibe → archive → PR). Personal only:
it sends code to Google and Mistral.

### Vault skills

[`nix/profiles/personal/vault.nix`](../nix/profiles/personal/vault.nix)
adds `system/.claude/skills/` (the `vault-*` Obsidian skills) to
`dotfiles.claude.skills` with the vault path substituted for `@VAULT@`,
and sets `OBSIDIAN_VAULT` for the
`notes`/`note` shell functions. Personal only. Notes include web clippings,
so the skills pre-approve only reading, the `obsidian` CLI and (for
`vault-today` and `vault-graduate`) writing inside the vault; any other
command still asks. `tests/skills.sh` fails on an unscoped Bash, Write or
Edit.

## Work profile

[`nix/profiles/work/claude.nix`](../nix/profiles/work/claude.nix): Claude
Code only through Ahold's TechNL gateway. DevAI CLI is the sanctioned
way in: `devai setup` once (Entra ID keyless sign-in, or a static key),
then `devai-claude` starts Claude Code through a temporary local
compatibility proxy. DevAI owns auth, the proxy and model routing;
`devai status` / `devai quota` show login state and budget. Install it
per its docs (`npm install -g @royalaholddelhaize/devai-cli`, needs a
GitHub Packages token). Requires Claude Code CLI **>= 2.1.285** (the
`claude-code` cask) — older builds reject `claude-opus-5-5` as
`unrecognized_model`.

Bash runs in the sandbox here too, forced on every rebuild like on m5
(`allowUnsandboxedCommands: false`; prompts unchanged), with the same
sandbox-only build caches, read denies, Docker access and git over SSH
([above](#git-pushpull-from-the-sandbox)). kubectl reaches
the AKS clusters through a wildcard (`*.hcp.westeurope.azmk8s.io`), since
the cluster hostnames are client identifiers; it matches any AKS API
server, so add your exact hosts with `/sandbox` (they survive rebuilds)
and the wildcard can go. Other hosts (the client's package registries,
say) prompt once per domain.

### The launchers (zsh functions)

- **`cc-work`** — refuses to start unless `devai-claude` is installed.
  It resolves the TechNL proxy URL from `pass-cli`
  (`pass://Ahold/TechNLGenAI/proxy_url`) for codemem's observer and
  **fails closed** if it is missing or malformed — without it the
  observer would default to `api.anthropic.com`. It pins that endpoint
  into `~/.claude/settings.json` (`env.CODEMEM_ANTHROPIC_ENDPOINT`, a
  local file, never the repo) and runs `devai-claude -- "$@"`, so its
  arguments are Claude Code's (`cc-work -p …`, `cc-work --resume`); call
  `devai-claude` directly for DevAI's own options.
- **`cc-work-desktop`** — the same preparation, then
  `devai-claude-desktop --detach`: DevAI starts its local proxy (kept
  running after the shell exits), switches the desktop app to its
  gateway profile (`Claude-3p`, its own chats, login and settings) and
  **restarts the app**. Run it from a regular terminal — the app's own
  terminal pane closes with it. Switch back under Developer → Configure
  Third-Party Inference; `devai status` shows the desktop state.

The rest of the work env lives in `settings.json`, so every session gets
it however it was launched: `CODEMEM_PROJECT`, model aliases `opus` →
`claude-opus-5-5`, `sonnet` → `claude-sonnet-5-5`, `haiku` →
`claude-haiku-4-5` (`ANTHROPIC_DEFAULT_*_MODEL`; `/model` can still pick
any other id the gateway serves — `devai status` lists them), and
`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` (no telemetry, error
reports, auto-updates or feature-flag calls to Anthropic). Also merged:
`skipWebFetchPreflight: true` (the preflight sends the target hostname
to `api.anthropic.com`) and `model: "opus"` as a default.

### Gateway check

[`gateway-check.sh`](../system/claude-work/hooks/gateway-check.sh)
(`UserPromptSubmit` + `PreToolUse`) blocks (exit 2, before anything is
sent — a blocked prompt makes zero API calls) unless the session has a
gateway URL (`ANTHROPIC_BASE_URL` or `CLAUDE_CODE_API_BASE_URL`) that
isn't `anthropic.com`, and a `CODEMEM_ANTHROPIC_ENDPOINT` that isn't
either. Both launchers pass; plain `claude` (no gateway) and the
desktop app in its normal mode (`ANTHROPIC_BASE_URL=https://api.anthropic.com`)
are blocked. Fixtures: [`tests/gateway-check.sh`](../tests/gateway-check.sh).

### Instructions

- The Ahold overlay — every `system/claude-work/ahold/*.md`, in name
  order — is appended to the global `CLAUDE.md` via
  `dotfiles.claude.instructions`. Add files alongside the existing ones;
  client *name* only, no internals.
- Ahold repos keep their instructions in `AGENTS.md`, which Claude Code
  doesn't auto-load. The `agents-md.sh` `SessionStart` hook injects the
  repo-root `AGENTS.md` (skipped if the repo's `CLAUDE.md` already
  imports `@AGENTS.md`); the overlay tells Claude to read nested
  `AGENTS.md` files before working in a subdirectory.
- `cc-tooling` (per-client agents and rules from a private repo) ships
  with this profile — see [Client tooling](client-tooling.md).

Agents set `model:` to an **alias** only (`opus` / `sonnet`), never a
full id, so on the work Mac every tier resolves to a TechNL id and an
agent can't route client work out of the gateway.

## Hub (Linux)

[`nix/hub/default.nix`](../nix/hub/default.nix) (`homeConfigurations.hub`)
gives the always-on T3 hub pod the shared plumbing (`claude-code.nix`),
the agent workflow (`agent-workflow.nix`) and the personal `orchestrate`
skill. The Bash sandbox is off (`sandbox.enabled = false`) because the
unprivileged pod is already the boundary and lacks the user namespaces
Linux sandboxing needs. It carries neither the vault skills nor a
codemem lane.

The hub has no Docker engine (a non-goal of the hub's design: a pod
can't run Colima, and a privileged Docker daemon reachable from the
agents would be root on its node). Its `CLAUDE.md` overlay,
[`system/claude-hub/hub.md`](../system/claude-hub/hub.md), makes CI
the agents' Docker instead: they run unit tests in the pod, push a work
branch for Testcontainers and other Docker-backed tests, wait for that
commit's pipeline with `glab`/`gh`, and fix until it is green, without
handing test runs to you. For Sytac's Azure DevOps repos it says what
the hub can't do: no SSH (clone with the HTTPS URL) and no Azure
Pipelines, so the agent reports a pushed branch instead of waiting on CI.
Their pull requests go through `az repos pr` from Bash, on the pod's
Azure DevOps token through the `az` launcher
([`system/bin/az.sh`](../system/bin/az.sh)); with no `az login` on the
hub, T3's own pull request tools don't work there. Agents complete or
abandon one only when you ask.

`claude-deepinfra`
([`system/bin/claude-deepinfra.sh`](../system/bin/claude-deepinfra.sh))
is the Binary path of the hub's "DeepSeek (DeepInfra)" T3 provider
instance: Claude Code on `deepseek-ai/DeepSeek-V4.1-Flash-1214` through
DeepInfra's Anthropic-compatible API, sharing `~/.claude` with the
subscription instance. It authenticates with the pod's
`DEEPINFRA_API_KEY` as `ANTHROPIC_AUTH_TOKEN`, which outranks the pod's
`CLAUDE_CODE_OAUTH_TOKEN`; maps every model slot, subagents included, to
DeepSeek and rewrites `--model`/`--fallback-model` (DeepInfra serves an
unmapped Claude id as the Claude model it resells, at Claude prices); and
drops the subscription token and the raw key from what the thread's
commands can see. No key lives in T3's settings. The model id is pinned in
the script, so it moves with the hub's `dotfiles.rev`
([`tests/claude-deepinfra.sh`](../tests/claude-deepinfra.sh); the hub CI
job also runs it against the built launcher).

## Docker (Colima)

[`nix/profiles/dev/docker.nix`](../nix/profiles/dev/docker.nix), on
every machine: a [Colima](https://github.com/abiosoft/colima) VM is
**the** Docker engine — Docker Desktop is gone. The shell, IntelliJ,
Testcontainers and Claude Code all use it.

- **The VM** — Colima's `default` profile, started at login by a
  launchd agent (`colima-default`): 4 CPUs, 6 GB RAM, 60 GB disk (vz,
  virtiofs). Its only mount is `~/projects`, writable, replacing
  Colima's default mount of all of `$HOME`. `colima.yaml` is a store
  symlink, which is safe because the agent starts Colima with
  `--save-config=false`; `sshConfig = false` keeps `~/.ssh/config`
  untouched.
- **Selection** — Colima makes `colima` the active docker context
  (written to `~/.docker/config.json`, app-owned and never symlinked),
  and `DOCKER_HOST=unix://~/.colima/default/docker.sock` plus
  `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock` (the
  socket path inside the VM, which Ryuk mounts) are set in the shell
  and in Claude's `settings.json` env (desktop-app sessions don't
  inherit the shell).
- **The CLI** — `docker` from nixpkgs with the compose and buildx
  plugins.
- **The Bash sandbox** (both Macs) — `docker.nix` allows the socket in
  `sandbox.network.allowUnixSockets` and sets `allowLocalBinding`, so
  sandboxed Claude can run `docker`, `docker compose` and Testcontainers
  itself. Accepted risk:
  containers have their own network (outside the sandbox's domain
  allowlist) and can write `~/projects`, which is why the sandbox gets
  no secrets to carry out (git-only SSH agent, read denies).

Day to day: bind mounts outside `~/projects` (including `$TMPDIR`) come
up empty inside containers; Testcontainers copies files over the API,
so `withCopyFileToContainer` works from anywhere. Status and recovery:
`colima status`; `colima stop` frees the RAM until the next login. To
restart it, and to apply changed settings such as its memory, kick the
launchd agent:
`launchctl kickstart -k gui/$(id -u)/org.nix-community.home.colima-default`.
A bare `colima start` fails ("error writing yaml file … permission
denied"): without the agent's `--save-config=false` it tries to save the
store-symlinked `colima.yaml`. Log: `~/.local/state/colima/default.log`.

Memory stays at 6 GB on purpose. Under vz the VM keeps every page it has
touched until it stops (the balloon device returns nothing on current
macOS), so a bigger VM ends up holding that much of the Mac's RAM.
amd64 images that compile a lot under qemu emulation, like the T3 hub's,
run out at 6 GB (12 GB worked); build those in their CI, which runs
natively.
Colima runs on Lima, which can break after a macOS or Colima update; a
stop/start usually fixes it.

What the sandbox gives up by allowing the socket, deliberately: a
container started from a sandboxed session can write anywhere under
`~/projects`, not just the current project; container traffic (image
pulls included) leaves through the VM, not the sandbox proxy, so
`allowedDomains` doesn't apply to it; and with `allowLocalBinding`,
sandboxed commands can reach any service listening on `localhost`.

Left over from the old setup (Colima `personal` profile) after the
first rebuild: `colima delete -p personal` removes its VM.

## codemem memory

[codemem](https://www.npmjs.com/package/codemem) gives Claude Code
persistent memory. [`nix/home/codemem.nix`](../nix/home/codemem.nix)
declares `dotfiles.codemem.lane` and `dotfiles.codemem.observer`; with a
lane set it writes the observer config to
`~/.config/codemem/<lane>.json`, creates `~/.codemem/<lane>/`, declares
the plugin and its marketplace, and puts `CODEMEM_DB`, `CODEMEM_CONFIG`,
`CODEMEM_PLUGIN_LOG` and `CODEMEM_CLAUDE_HOOK_{SPOOL,LOCK,CONTEXT}_DIR`
in the settings env (the plugin's hooks, MCP server and viewer inherit
them).

| Profile | Lane | Observer | Extraction goes through |
|---|---|---|---|
| personal | `personal` | `claude_sidecar`, `claude-haiku-4-5` | local Claude (Max) |
| work | `work` | `api_http` / `anthropic`, `claude-haiku-4-5`, `api-key` header | the TechNL proxy (`CODEMEM_ANTHROPIC_ENDPOINT`, pinned by `cc-work`) |

The work observer's key comes from a `pass-cli` command in its config
(`pass://Ahold/TechNLGenAI/api_key`, cached five minutes). codemem's
Anthropic observer ignores `observer_base_url` and calls
`api.anthropic.com` unless `CODEMEM_ANTHROPIC_ENDPOINT` is set, which is
why `cc-work` and the gateway check insist on it. The extraction sweep
runs in the viewer the MCP server auto-starts (~2 min after a session
goes idle), so work extraction stays in the TechNL channel.

**Pinned plugin, unpinned package.** The marketplace is declared inline
(`replace`, so nothing of the old github source lingers), with the
plugin's folder pinned to one upstream commit (`ref` + `sha`, today
v0.46.3): its hooks and MCP launch command can't change until the pin
is bumped in a PR. To bump, take a release tag's commit
(`git ls-remote https://github.com/kunickiaj/codemem 'refs/tags/vX^{}'`)
and update `ref` and `sha` together in `codemem.nix`. Still unpinned:
those hooks and the MCP server run the codemem npm package with
`npx -y`, so the package itself is npm's latest. If an existing install
keeps loading codemem from the old github marketplace after the
rebuild, remove it once (`claude plugin marketplace remove
codemem-marketplace`; memories in `~/.codemem` stay) and start a
session.

**No secrets live in the repo.** The TechNL key and proxy URL are
resolved at runtime via `pass-cli`, and paths use
`config.home.homeDirectory`, so the modules survive a change of host or
username. Prereqs: `pass-cli` (a `dev` brew) and Node 24.15+ (the
plugin's hooks run `node`, its MCP server `npx`) — mise's global Node
LTS covers it.

## History

- **Two lanes on one Mac** (until October 2026): m5 ran a personal
  `~/.claude` and a work `~/.claude-work` side by side, with a guard
  hook keeping the client tree out of the personal lane, a Colima VM
  only for personal sessions and Docker Desktop for everything else.
  Replaced by one role per machine; see git history before `7714277`.
  On m5, `~/.claude-work`, `~/.codemem/work-ahold` and
  `~/.config/codemem/work-ahold.json` hold client data: delete them by
  hand. Until then every rebuild warns, and the weekly backup skips them
  (it backs up only the Mac's own codemem lane).
- **OpenCode** was replaced by Claude Code as the configured agent: its
  config, agents and client tooling are gone. The `opencode` CLI itself
  is still installed on both Macs by the `dev` profile, by choice. Old
  config leftovers: `~/.local/share/opencode`, `~/.cache/opencode`,
  `~/.config/opencode`.
- **claude-mem** was replaced by codemem. On a machine that still has
  it: `npx claude-mem uninstall`, then `rm -rf ~/.claude-mem` if you
  don't want its memories.

## Agent workflow

One planning workflow on every machine: OpenSpec decides what gets built
(`/openspec-propose` → implement → `/openspec-archive-change`), twelve of
Matt Pocock's skills decide how to work (`grilling`, `tdd`,
`diagnosing-bugs`, …). Both are pinned in the flake
(`nix/home/agent-workflow.nix`); the global `CLAUDE.md` says when to use
which. On m5 the `orchestrate` skill adds Neon/Vibe orchestration. The
specialist agents in `system/.claude/agents/` stay, with model tiers as
aliases each machine maps to its own models. Superpowers and `/flow`
were retired for this in December 2026.

Full reference: [Agent workflow](agent-workflow.md).

## Repo-level Claude config

- `CLAUDE.md` at the repo root is the agent entry point; it defers to
  `docs/` for detail. `AGENTS.md` is a symlink to it so tools that read
  the cross-tool `AGENTS.md` convention see the same guidance.
- `.gitignore` excludes `/.claude/` at the repo root (machine-local
  Claude Code worktree state) — distinct from `system/.claude/`, which
  is versioned.
- The global git ignores (`nix/home/git.nix`) exclude
  `**/.claude/settings.local.json` and `**/CLAUDE.local.md` in every
  repo: they hold per-machine approvals and notes.
