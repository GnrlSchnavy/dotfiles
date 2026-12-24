# Hosts

Every machine gets a directory under `nix/hosts/<name>/` holding its
descriptor (`default.nix`) and what only that machine has: `dock.nix`.
Everything a machine shares with others of its **role** — apps,
packages, git identity, Claude Code — comes from the profiles the
descriptor lists (see [nix/profiles/README.md](../nix/profiles/README.md)):
`dev` plus exactly one of `personal` / `work`, and `sytac` only next to
`personal`.

## Inventory

| Host | Machine | User | Profiles | Notes |
|---|---|---|---|---|
| `m5` | Apple Silicon Mac, personal | `yvan` | `dev`, `personal`, `sytac` | Personal and Sytac's own internal projects; no client work. Claude Code on Claude Max. Its host module keeps automatic security updates on and Remote Login off, and sets the lock-screen contact text |
| `work` | Client-issued Mac (Ahold), managed by the client's device management | `pnl1ln25` | `dev`, `work` | Its LocalHostName is a client asset tag, so it's selected with `DOTFILES_HOST=work` (see below). Claude Code only through DevAI/TechNL |
| `ci` | GitHub Actions `xcode-27` (macOS 27) runner | `runner` | `dev`, `personal`, `sytac` | Fresh-install test target only. Mirrors m5 (its profiles and `../m5/dock.nix`) with the CI overrides in `runner.nix` (casks forced to `[]`, no upgrade; Homebrew is nix-homebrew's, zap included). Never use on a real machine |
| `ci-work` | GitHub Actions `xcode-27` (macOS 27) runner | `runner` | `dev`, `work` | Same, for the work Mac: its profiles and `../work/dock.nix`, with `../ci/runner.nix`. Never use on a real machine |
| `template` | — | — | `dev`, `personal` | Copy source for onboarding; placeholders `REPLACE_ME_*`. Not a host, but `nix flake check` evaluates it (with m5's dock), so a change that breaks onboarding fails CI |

CI installs both roles: `ci` (m5's profiles) and `ci-work` (the work
Mac's) each get a fresh install on every PR. Installing the work profile
needs neither DevAI nor a Proton Pass login; only launching `cc-work`
does, so that part is never exercised in CI.

### Decommissioned

`m4` (Apple Silicon Mac, personal, user `yvan`) was the original host.
The machine was sold in **August 2026** and its descriptor removed.
Its per-host modules are recoverable from git history:

```bash
git show 8594049:nix/hosts/m4/homebrew.nix
```

Until October 2026 m5 also served as the work machine, running a
personal and a work Claude Code setup side by side; client work moved
to the client-issued Mac.

## The hub (not a darwin host)

[`nix/hub/default.nix`](../nix/hub/default.nix) is a standalone Linux
(`x86_64-linux`) home-manager configuration (`homeConfigurations.hub`),
not a nix-darwin host, so it lives outside `nix/hosts/`. It configures
the always-on T3 Code server pod on the homelab k3s cluster (user
`agent`, `/home/agent`) with the shared Claude Code plumbing, the agent
workflow, the `orchestrate` skill, and a personal HTTPS git setup backed
by scoped environment tokens (`GITHUB_TOKEN`, `GITLAB_TOKEN`, and
`AZURE_DEVOPS_TOKEN` for Sytac's Azure DevOps); SSH-style GitHub and
GitLab remotes are rewritten to HTTPS, since the hub has no SSH keys, and
any other SSH remote fails at once with the HTTPS form to use
(`system/bin/git-ssh-unavailable.sh`). Repos with an Azure DevOps remote
commit as Sytac (`nix/profiles/sytac/identity.nix`), unsigned, and agents
open their pull requests with `az repos pr`: the sytac profile's `az`
launcher (`nix/profiles/sytac/az.nix`) hands it `AZURE_DEVOPS_TOKEN`,
with no `az login` on the hub. It also carries offline Kubernetes tools (`kubectl`,
`kustomize`, `kubeseal`, `kubeconform`, `yamllint`, `gitleaks`) for
GitOps repos; it has no cluster access. `claude-deepinfra` runs Claude
Code on DeepSeek through DeepInfra for the hub's second Claude provider
instance ([claude-code.md](claude-code.md#hub-linux)). Its
activation package is built in CI and baked into the hub's container
image.

## The dotfiles clones

[`nix/home/git.nix`](../nix/home/git.nix) assumes this repo may be
cloned twice: `~/projects/personal/dotfiles` to edit and `~/.dotfiles`
to rebuild from. Both always commit with the personal git identity and
GitHub login and run the repo's `.githooks/`, on every machine (the work
profile's identity applies everywhere else). A change made in the
editing clone reaches the machine after commit, push, `git pull` in
`~/.dotfiles` and a rebuild; to try it before pushing, rebuild straight
from the editing clone
(`sudo darwin-rebuild switch --flake ~/projects/personal/dotfiles/nix#m5`).
With a single clone, keep it at `~/.dotfiles`.

## Onboarding the work Mac

The descriptor is filled in (`nix/hosts/work/default.nix`). The Mac's
hostname is set by the client's device management, so don't rename it:
the flake host stays `work` and is selected with `DOTFILES_HOST`.

1. Check whether Zscaler inspects TLS ([Zscaler](#zscaler-on-the-work-mac)).
2. `xcode-select --install`, then:
   ```bash
   git clone https://github.com/GnrlSchnavy/dotfiles.git ~/.dotfiles
   cd ~/.dotfiles && DOTFILES_HOST=work ./setup.sh
   ```
   After the first rebuild the flake sets `DOTFILES_HOST=work` in every
   shell, so later rebuilds (`update.sh`, the usual command) find it.
3. Sign in, once: `pass-cli login` (Proton Pass: the TechNL refs and the
   SSH keys), the Keychain fix for `pass-cli`
   ([docs/ssh.md](ssh.md#prerequisites-once-per-mac)), then install the
   DevAI CLI and run `devai setup`
   ([docs/claude-code.md](claude-code.md#work-profile)).
4. Check SSH (`ssh -T git@github.com`, `ssh -T git@github-personal`) and
   start Claude Code with `cc-work`.

### Zscaler on the work Mac

Zscaler may intercept HTTPS and re-sign it with the client's root
certificate. macOS apps trust it (device management installs it), but
Nix, nixpkgs' git and curl, Node and the JDKs carry their own CA bundles
and would reject it. Check before installing:

```bash
for h in cache.nixos.org github.com repo.maven.apache.org registry.npmjs.org; do
  printf '%s: ' "$h"
  openssl s_client -connect "$h:443" -servername "$h" </dev/null 2>/dev/null |
    openssl x509 -noout -issuer
done
```

An issuer naming Zscaler means that host is intercepted.

## Onboarding a new Mac

1. Copy the template (on any machine, then commit):
   ```bash
   cp -r nix/hosts/template nix/hosts/<hostname>   # hostname = scutil --get LocalHostName
   cp nix/hosts/m5/dock.nix nix/hosts/<hostname>/
   ```
2. Edit `nix/hosts/<hostname>/default.nix`: replace every
   `REPLACE_ME_*` (hostname, username, the `users.users.<name>.home`
   line), pick the `profiles`, set `nixpkgs.hostPlatform`
   (`aarch64-darwin` unless Intel). Prune `dock.nix`. The `hostname`
   must match the folder name; `nix/flake.nix` registers every folder in
   `nix/hosts/` (except `template`) by itself, and a mismatch fails
   evaluation with a message naming both.
3. `git add nix/hosts/<hostname>/` — **flakes only read git-tracked
   files**; setup.sh refuses an untracked descriptor. Ship it with
   `git commit` and `dotpr` (`master` only takes PRs).
4. On the new machine: clone and run `./setup.sh`. It detects the
   hostname, verifies the descriptor exists and is tracked, installs Homebrew + Nix,
   moves conflicting `/etc` files aside and bootstraps nix-darwin, which
   also creates `~/.claude/settings.json` from the repo snapshot.

## Descriptor gotchas

- `hostname` is the flake host name. `setup.sh`, `update.sh`,
  `check.sh` and the rebuild command use `$DOTFILES_HOST` when set (the
  flake sets it on every machine after the first rebuild), else
  `scutil --get LocalHostName` — so name a new host after its
  LocalHostName, or install it with `DOTFILES_HOST=<host> ./setup.sh`.
- `username` must match `whoami`; it feeds `system.primaryUser`,
  nix-homebrew's `user`, the home-manager user, and the nvim
  `flakePath` (`/Users/<username>/.dotfiles/nix`).
- Omitting `users.users.<name>.home` breaks the rebuild (home-manager
  type error on `home.homeDirectory`).
- `personal` and `work` set the same options (codemem lane, git
  identity) and must never share a machine; listing both fails
  evaluation on the conflicting codemem lane.
- `system.stateVersion = 5` and `home.stateVersion = "25.11"` are
  pinned; bump only after reading the respective release notes.
