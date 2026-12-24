# Profiles — what each machine gets

Every Mac gets the shared base plus the `dev` profile, and exactly one of
`personal` or `work`; `sytac` is an add-on next to `personal`:

| Host | Profiles | Role |
|---|---|---|
| `m5` | `dev` + `personal` + `sytac` | Personal Mac, also for Sytac's own internal projects. No client work, ever. |
| `work` | `dev` + `work` | Client-issued Mac (Ahold). Client work only. |
| `ci` | `dev` + `personal` + `sytac` | GitHub Actions fresh-install test of m5's setup. |

This doc describes what you end up with on each. How profiles are wired
and where a change belongs: [`nix/profiles/README.md`](../nix/profiles/README.md)
and [architecture.md](architecture.md#profiles). `tests/docs.sh` fails when
an app or brew in a profile's `homebrew.nix` isn't named here.

## At a glance

| | m5 (`personal`) | work (`work`) |
|---|---|---|
| Extra apps | Proton suite, Signal, WhatsApp, Discord, Slack, Steam, … | Slack, GitHub Copilot, Signal, WhatsApp, Tailscale (Outlook, Teams etc. preinstalled by the client) |
| Git identity | personal (`yvan`, gmail); Sytac in repos with an Azure DevOps remote (`sytac`) | work (`yvanstemmerik-ah`, ah.nl); the dotfiles repo still commits as personal |
| Claude Code backend | Claude Max login | TechNL GenAI gateway via DevAI CLI only |
| Start Claude with | `claude` or the desktop app | `cc-work` or `cc-work-desktop` |
| Bash sandbox | always on | always on |
| Plugins | codemem + code-review, playwright, … (superpowers off) | codemem only |
| Blocking hooks | none | gateway check on every prompt and tool call |
| Extra `CLAUDE.md` | — | Ahold overlay (data isolation, stack) |
| codemem extracts via | local Claude (Max) | TechNL proxy |
| Vault skills (`vault-*`) | yes | no |
| Sign-ins after install | `pass-cli login` | `pass-cli login`, DevAI CLI install + `devai setup`, work SSH key |

## Every machine — the shared base

Not a profile: `nix/modules/` and `nix/home/` apply to every host.

- **macOS defaults** (`modules/system.nix`): Touch ID for sudo, caps
  lock → escape, dark mode, fast key repeat, no autocorrect/smart quotes,
  Finder in column view with path bar, screen locks immediately, guest
  login off, and a rebuild warning while FileVault is off. (m5's lock
  screen shows a contact email: its host module.)
- **Homebrew policy** (`modules/homebrew.nix`): `cleanup = "zap"` — what
  isn't declared for the host is uninstalled on rebuild; brew
  auto-updates and upgrades on every rebuild. Formulae and casks from
  third-party taps are trusted one by one, automatically
  (`modules/homebrew-trust.nix`). Homebrew analytics are off
  (`HOMEBREW_NO_ANALYTICS`, set in nix-homebrew's `brew` launcher).
- **Nix itself** (`modules/nix.nix`): unfree packages allowed, weekly
  garbage collection of generations older than 30 days, store dedup.
- **Shell** (`home/zsh.nix`, `modules/environment.nix`): zsh with
  autosuggestions and syntax highlighting, fzf (Ctrl-R history, Ctrl-T
  files), zoxide (`z`/`j`), kubectl completion and aliases (`k`, `kg`,
  `kgp`, `kgd`, `kgs`, `kga`, `kd`, `kaf`, `kdf`), `notes`/`note` (nvim in
  the notes folder), `EDITOR`/`VISUAL` = nvim.
- **Neovim**: NixVim (Catppuccin, LSP, Telescope, Treesitter), built per
  host by `mkNvim` ([nvim-cheatsheet.md](nvim-cheatsheet.md)).
- **Java & Node** (`home/mise.nix`): Temurin 25 (default) and 21, Node
  LTS; per-project versions from `.java-version` / `.nvmrc` / `mise.toml`.
- **Git** (`home/git.nix`): SSH for GitHub, rebase on pull, histogram
  diffs, rerere, global ignores; personal identity unless the profile
  overrides it; both dotfiles clones always commit as personal and run
  the repo's pre-commit lint.
- **Secrets** (`home/secrets.nix`): `pass-check`, `pass-get`,
  `pass-render` around Proton Pass ([secrets.md](secrets.md)).
- **Agent workflow** (`home/agent-workflow.nix`): the OpenSpec CLI
  (2.x, from nixpkgs-unstable) and its skills (`/openspec`,
  `/openspec-propose`, `-apply-change`, `-archive-change`, …), and twelve
  of Matt Pocock's skills (`grilling`, `/grill-with-docs`, `tdd`,
  `diagnosing-bugs`, `domain-modeling`, …), all pinned in the flake. The
  global `CLAUDE.md` says when to use which ([agent-workflow.md](agent-workflow.md)).
  `OPENSPEC_TELEMETRY=0` and `DO_NOT_TRACK=1` everywhere.
- **Claude Code plumbing** (`home/claude-code.nix`): one config dir,
  `~/.claude`; the shared specialist subagents (~28) and the
  `/search-web` command; the global `CLAUDE.md`; `~/.claude/skills`
  assembled from every profile's skills; the settings merge that writes each profile's owned keys
  into `~/.claude/settings.json` on every rebuild.
- **Git push and pull from Claude's sandbox** (`home/sandbox-git.nix`):
  the sandbox reaches `github.com` and may use the SSH agent holding the
  git keys (m5: `SSH-git`; work: `SSH-work`, GitHub keys only), and a
  `git()` wrapper sends sandboxed git over SSH through the sandbox proxy.
- **codemem plumbing** (`home/codemem.nix`): persistent memory for
  Claude Code; the profile picks the lane and how memories are extracted.
  `codemem-setup` installs the plugin immediately if a session hasn't yet.

## `dev` — every machine

[`nix/profiles/dev/`](../nix/profiles/dev/)

### Apps (Homebrew casks)

| Group | Apps |
|---|---|
| Browsers | `brave-browser`, `firefox`, `google-chrome` |
| Productivity | `alfred`, `obsidian`, `rectangle` |
| Passwords | `proton-pass` (the app; `pass-cli` below reads the same vaults) |
| Music | `spotify` |
| Communication | `signal`, `slack`, `whatsapp` |
| Networking | `tailscale-app` (the homelab, on a personal Mac) |
| Dictation | `wispr-flow` (cloud transcription — dictated audio goes to Wispr's servers; on the client Mac too, by choice) |
| Development | `intellij-idea`, `visual-studio-code`, `ghostty`, `claude` (desktop app), `claude-code` |

### CLI tools

From nixpkgs (`packages.nix`): `git`, `jq`, `ripgrep`, `fd`, `bat`, `tree`,
`curl`, `wget`, `htop`, `fastfetch`, `unzip`, `p7zip`, `mkalias`, `tmux`,
`gnupg`, `maven`, `kotlin`, `kdoctor` (Kotlin Multiplatform check),
`pnpm`, `kubectl`, `helm`, `kubeseal`, `gh`.

From Homebrew, each for a stated reason (`homebrew.nix`):

| Brew | Why not nixpkgs |
|---|---|
| `fluxcd/tap/flux` | official tap; tracks the cluster's controller releases |
| `protonpass/tap/pass-cli` | official tap; brew owns its updates |
| `opencode` | releases about weekly; stable nixpkgs lags. On the client Mac too, by choice; there OpenCode is outside the DevAI gateway, so point it only at providers the client allows |

### Alfred on Cmd-Space

`alfred.nix`, on every rebuild:

- turns off Spotlight's Cmd-Space ("Show Spotlight search"; Finder's
  Opt-Cmd-Space search window is left alone) and applies it without
  logging out;
- sets Alfred's hotkey to Cmd-Space. Alfred keeps it per machine in a
  folder it creates on its **first launch**, so on a new Mac: open Alfred
  once, rebuild, then restart Alfred.

### Docker (Colima)

`docker.nix`: a Colima VM (profile `default`) starts at login and is the
only Docker engine — there is no Docker Desktop.

- `docker`, `docker compose`, `docker buildx` come from nixpkgs.
- Colima is the active docker context; the shell also gets `DOCKER_HOST`,
  and Testcontainers gets `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE`. Claude
  Code sessions get both through `~/.claude/settings.json`.
- 4 CPUs, 6 GB RAM, 60 GB disk. The VM holds on to memory it has used until it stops.
- Containers see host files under **`~/projects` only** — bind-mounting
  anything outside it gives an empty directory.
- `colima status`; restart (also after changing its settings):
  `launchctl kickstart -k gui/$(id -u)/org.nix-community.home.colima-default`.
  Not a bare `colima start`: it tries to save the read-only `colima.yaml`
  and fails. Log in `~/.local/state/colima/default.log`. Details:
  [claude-code.md](claude-code.md#docker-colima).

### Ghostty

`ghostty.nix` writes `~/.config/ghostty/config` (home-manager's
`programs.ghostty`; the app itself is the cask): Catppuccin Latte/Mocha
following the system appearance, 14px padding, a steady block cursor,
shell integration with SSH env forwarding, and Shift-Enter as its own key.

- It is a read-only store symlink: change it in `ghostty.nix` and
  rebuild, then reload in Ghostty (Cmd-Shift-,).
- No `font-family`: Ghostty embeds JetBrains Mono and the Nerd Font
  symbols, so no patched font is installed.
- Keep `~/Library/Application Support/com.mitchellh.ghostty/` free of
  `config`/`config.ghostty`: macOS loads that folder after
  `~/.config/ghostty/` and it overrides the Nix config. Ghostty writes a
  comment-only template there if it starts with no config at all (before
  the first rebuild); delete it.

## `personal` — m5

[`nix/profiles/personal/`](../nix/profiles/personal/)

### Apps (Homebrew casks)

| Group | Apps |
|---|---|
| Communication | `discord` (Signal, Slack and WhatsApp are in `dev`) |
| Media | `vlc`, `jellyfin-media-player`, Feishin (music; pinned dmg via Nix); Spotify is in `dev` |
| Proton | `proton-drive`, `proton-mail`, `proton-mail-bridge`, `protonvpn` (Proton Pass is in `dev`) |
| Development | `t3-code` (T3 Code, a front end for Claude Code), `android-studio` (for the Zegmaar Android app) |
| Kubernetes | `lens` (homelab k3s; not on the work Mac) |
| Browsers | `tor-browser` |
| Dictation | `handy` (local; Wispr Flow is in `dev`) |
| Games | `steam`, `crossover` |
| Utilities and security | `little-snitch`, `knockknock`, `oversight`, `taskexplorer`, `etcher` |

### CLI tools

From nixpkgs: `ansible`, `nmap`, `stripe-cli`, `ffmpeg-headless` (T3 Code's view
of the Android emulator), `glab` (GitLab). From Homebrew: `clamav`
(brew keeps freshclam's config and signature database writable; the Nix
build doesn't).

### Firewall

`firewall.nix`: the macOS application firewall, re-applied on every
rebuild. Apple's own signed software may accept connections; any other
app that listens (`java` running a dev server, Spotify, Steam) gets one
macOS prompt, and Deny keeps it unreachable from the network (`localhost`
is unaffected). Stealth mode on.

### Git

The personal identity (`yvan`, gmail, GitHub user `GnrlSchnavy`) — the
shared default, nothing to override.

### SSH

`ssh.nix`: keys from Proton Pass ([docs/ssh.md](ssh.md)) — GitHub
(GnrlSchnavy) and GitLab (yvanpersonal) from vault `SSH-git`, the homelab
(`ssh nas-1`, `node-1` … `node-5`, `ha`) from `SSH-personal`, each served
by its own agent; Claude's sandbox gets only the git one. No key files on
disk.

### Homelab (k3s)

`kube.nix`: `kube-render` writes `~/.kube/config` from a committed
template and the Proton Pass item `Infra/k3s`
([docs/secrets.md](secrets.md#homelab-kubeconfig));
`sealed-secrets-backup` / `sealed-secrets-keys` keep the Sealed Secrets
controller's keys in `Infra` ([docs/secrets.md](secrets.md#sealed-secrets-keys)).
The launchd agent `homelab-secrets` runs the render and the backup at login
and daily.

`ansible.nix`: `ANSIBLE_VAULT_PASSWORD_FILE` points every Ansible run at
`ansible-vault-pass`, which prints the vault password from
`Infra/Ansible` ([docs/secrets.md](secrets.md#ansible-vault-password)),
so no password file sits on disk. `hass.nix`: `hass` is hass-cli with the
server URL and token from `Infra/Home Assistant`, fetched per call
([docs/secrets.md](secrets.md#home-assistant-token)).

### Claude Code — Claude Max, sandboxed

`claude.nix`. Sign in to your Claude Max account in the desktop app or
`claude`; there is no launcher.

- **Bash sandbox, always on** (macOS Seatbelt). Commands can't fall back
  to running unsandboxed, even in auto mode. Allowed beyond the project:
  writes to its own build caches (`~/.cache/claude-sandbox`),
  `~/projects/template-flux`, `~/projects/t3-hub` and `~/.dotfiles`; network to
  Maven Central, Gradle, npm, the k3s API, Cloudflare's API (wrangler)
  and GitHub (SSH); the Colima socket (so Claude can run `docker` and
  Testcontainers); localhost binding (tests reaching published ports).
  Secrets it never needs are unreadable ([claude-code.md](claude-code.md#secrets-claude-cant-read)).
- **Plugins**: codemem, frontend-design, context7,
  code-review, code-simplifier, skill-creator, playwright, feature-dev,
  kotlin-lsp (clangd-lsp, swift-lsp and superpowers off). Fetched by the first
  interactive session.
- **Lint in the sandbox**: `DOTFILES_LINT_PATH` gives the dotfiles'
  pre-commit hook its tools, since `nix develop` can't run there.
- **codemem**: lane `personal` (`~/.codemem/personal`), memories
  extracted by the local Claude sidecar on your Max login.

### Obsidian vault

`vault.nix`: the `vault-*` skills (`/vault-today`, `/vault-close`,
`/vault-context`, …) with the vault path filled in, and `OBSIDIAN_VAULT`
so `notes`/`note` open the vault.

### After a fresh install

`pass-cli login` and the Keychain fix for `pass-cli`
([docs/ssh.md](ssh.md#prerequisites-once-per-mac)); SSH keys then come
from Proton Pass.

## `sytac` — Sytac's own projects, on m5

[`nix/profiles/sytac/`](../nix/profiles/sytac/)

For the bench between clients: Sytac's internal projects in its Azure
DevOps organization. Not client work, so it lives on the personal Mac,
next to `personal`; never on a client Mac.

- **SSH** (`ssh.nix`): `ssh.dev.azure.com` with an RSA key (Azure DevOps
  takes no other type) from the Proton Pass vault `SSH-git`
  ([docs/ssh.md](ssh.md)). Clone with the SSH URL from the repo's
  **Clone** button: `git@ssh.dev.azure.com:v3/<org>/<project>/<repo>`.
- **Git** (`git.nix`): any repo with a remote on
  `git@ssh.dev.azure.com:v3/…` commits as you at Sytac and signs with
  the Azure DevOps key, wherever it's cloned (`includeIf
  hasconfig:remote.*.url`). Everything else stays personal.
- **Claude Code**: the same Max login and sandbox as `personal`. The
  sandbox's agent holds the key, so commits Claude makes are signed too,
  but it can't reach `ssh.dev.azure.com`: you pull and push from your own
  terminal.
- **Azure CLI** (`packages.nix`, `az.nix`): `az` with the `azure-devops`
  extension. T3 Code's pull request tools need it for Azure DevOps: they
  push the branch and open, read and follow the pull request outside the
  sandbox. `az` is a launcher
  ([`system/bin/az.sh`](../system/bin/az.sh)) that turns off its
  telemetry to Microsoft and its per-command log files under `~/.azure`,
  however it's started. Without those log files it also runs in Claude's
  Bash sandbox, which can read `~/.azure` (`personal/claude.nix`) but not
  write it. The hub uses the same launcher. It runs the stock
  `azure-cli`, which cache.nixos.org has, and loads the extension through
  `AZURE_EXTENSION_DIR`: `azure-cli.withExtensions` would build the whole
  CLI from source, minutes on every hub image build.
- **The hub** works on Sytac repos too, over HTTPS with an Azure DevOps
  token instead of the key, as Sytac but unsigned
  ([hosts.md](hosts.md#the-hub-not-a-darwin-host)). The name and email
  live in `identity.nix`, shared by both.

### After a fresh install

Sign `az` in once: `az login --allow-no-subscriptions`, then
`az devops configure --defaults organization=https://dev.azure.com/sytac`.
The key comes from `SSH-git`. Azure DevOps
wants a web sign-in now and then (about every 30 days) or the SSH key
stops working, and the organization may expire keys: then rotate it
([docs/ssh.md](ssh.md#adding-or-rotating-a-key)).

## `work` — the client Mac

[`nix/profiles/work/`](../nix/profiles/work/)

### Apps (Homebrew casks)

`github-copilot-app`; Slack, Signal, WhatsApp and Tailscale come from
`dev`. No other personal apps.

Outlook, Teams and the other Microsoft apps come preinstalled by the
client's device management, so they aren't declared: brew refuses to
install over an app it didn't install, which would fail the rebuild.
`zap` only removes what Homebrew installed, so it leaves them alone.
The same goes for any other app the client preinstalls — leave it out
of the profiles for that machine.

### CLI tools (nixpkgs)

`packages.nix`: `azure-cli` and `kubelogin`, for kubectl access to the
Tech NL KaaS (AKS) clusters: `az login`, `az aks get-credentials`, then
`kubelogin convert-kubeconfig -l azurecli`. `claude.nix` lets the Bash
sandbox reach the AKS API servers (`*.hcp.westeurope.azmk8s.io`) and
`login.microsoftonline.com`, with az's log file off, so Claude can run
kubectl too.

### Git

`git.nix`: work identity by default (`yvanstemmerik-ah`,
`yvan.stemmerik@ah.nl`, GitHub user `yvanstemmerik-ah`). The dotfiles
clones still commit as personal.

### SSH

`ssh.nix`: keys from the Proton Pass vault `SSH-work`
([docs/ssh.md](ssh.md)). `github.com` is the work account;
`github-personal` is your personal account with its own key, and git
sends every `GnrlSchnavy` repo there (these dotfiles included).

### Maven

`maven.nix`: `~/.m2/settings.xml` comes from a note in the client vault
(the client's registries and GitHub Packages token stay out of this
repo); `m2-render` writes it, and the launchd agent `m2-render` does at
login and daily ([docs/secrets.md](secrets.md#maven-settingsxml)).

### Claude Code — only through the gateway

`claude.nix`. Client content must stay inside the sanctioned TechNL GenAI
gateway; it must never reach `api.anthropic.com` directly or a Claude Max
login. DevAI CLI (Ahold's launcher) owns the gateway auth, its local
proxy and model routing.

- **Start sessions with**:
  - `cc-work` — `devai-claude` in a terminal;
  - `cc-work-desktop` — `devai-claude-desktop`, which switches the
    desktop app to its gateway profile and restarts it (run it from a
    normal terminal, not the app's own).

  Both first check that DevAI is installed, resolve the TechNL proxy URL
  from Proton Pass and pin it as codemem's endpoint — and refuse to start
  if any of that fails.
- **Gateway check** (`system/claude-work/hooks/gateway-check.sh`): runs on
  every prompt and tool call and blocks unless the session has a
  non-Anthropic gateway URL and codemem's endpoint is the TechNL proxy.
  Plain `claude`, or the desktop app in its normal mode, is blocked.
- **Repo instructions**: Ahold repos keep theirs in `AGENTS.md`, which
  Claude Code doesn't load by itself; a SessionStart hook injects the
  repo-root one.
- **Ahold overlay**: every `system/claude-work/ahold/*.md` is appended to
  the global `CLAUDE.md` — the data-isolation rules and the stack notes.
- **Models**: the `opus` / `sonnet` / `haiku` aliases map to the ids the
  gateway serves (`ANTHROPIC_DEFAULT_*_MODEL`); default model `opus`.
  Subagents use aliases, so they stay inside the gateway too.
- **No calls to Anthropic**: telemetry, error reports, auto-updates and
  feature flags are off; WebFetch's preflight (which sends the hostname
  to Anthropic) is skipped.
- **Bash sandbox, always on**, as on m5: its own build caches, the Colima
  socket, the read denies, git over SSH to GitHub; the AKS hosts above,
  other hosts prompt per domain.
- **No extra plugins** — only codemem. Add plugins in `claude.nix` if
  you want them there.
- **codemem**: lane `work` (`~/.codemem/work`), memories extracted
  through the TechNL proxy with a key read from Proton Pass.
- **`cc-tooling`**: applies per-client Claude Code tooling (agents,
  `CLAUDE.md` / `AGENTS.md` files) from a private repo into client
  checkouts without committing it ([client-tooling.md](client-tooling.md)).

### After a fresh install

1. `pass-cli login` — the work profile reads
   `pass://Ahold/TechNLGenAI/{api_key,proxy_url}`.
2. Install the DevAI CLI (a global npm package from the client's
   registry — not managed by Nix), then `devai setup`.
3. The Keychain fix for `pass-cli` ([docs/ssh.md](ssh.md#prerequisites-once-per-mac));
   SSH keys then come from Proton Pass.
4. Check: `cc-work` starts and a prompt goes through; `git config
   user.email` shows the work address; `docker ps` works.

Onboarding runbook (hostname, username, `setup.sh`):
[hosts.md](hosts.md#onboarding-the-work-mac).
