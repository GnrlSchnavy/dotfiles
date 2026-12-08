# Maintenance Scripts

Helpers for the day-to-day care of this dotfiles setup. None of them
are required — `darwin-rebuild` does the heavy lifting — but they
package up common workflows. See
[`docs/operations.md`](../docs/operations.md) for the full operations
guide.

## `update.sh`

Pull the repo, build, then switch: it applies `master`, nothing newer.

```bash
./scripts/update.sh
```

It stops if the pull fails, and builds before switching: if the build
fails nothing is applied. Pulled commits are applied as root, so it lists
them (`git log --stat`) and asks first; answering no undoes the pull.
Roughly:

```bash
git pull --ff-only
darwin-rebuild build --flake ~/.dotfiles/nix#${DOTFILES_HOST:-$(scutil --get LocalHostName)}
sudo darwin-rebuild switch --flake ~/.dotfiles/nix#${DOTFILES_HOST:-$(scutil --get LocalHostName)}
```

It doesn't bump flake inputs: `master` only takes PRs, so newer inputs
come from the weekly lock-update PR, which CI tests first (see
[`docs/ci.md`](../docs/ci.md)). For one sooner: Actions → update
flake.lock → Run workflow (`gh workflow run update-flake-lock.yml`),
merge its PR once green, then run `update.sh`.

## `check.sh`

Health check. Verifies:

- Repo is at `~/.dotfiles`, branch is clean
- `nix`, `darwin-rebuild`, `brew` are on PATH
- A host descriptor exists for this machine
- Every home-manager-managed symlink resolves
- Common tooling (`git`, `kubectl`, `nvim`, etc.) is reachable
- mise is on PATH and its configured Java/Node versions are installed

Run it after a rebuild or whenever something feels off.

```bash
./scripts/check.sh
```

## `backup.sh`

Copies the state git can't regenerate into
`~/.dotfiles-backups/<timestamp>/` (owner-only, since some of it can
hold credentials):

- Claude Code's `~/.claude/settings.json` and `~/.claude.json` (app-owned)
- this Mac's codemem memory database (`~/.codemem/<lane>/mem.sqlite`,
  the lane from `$CODEMEM_LANE`; every lane if that's unset), via
  `sqlite3 .backup` so a running observer doesn't corrupt the copy
- `~/.docker/config.json`
- Homebrew package lists, macOS / nix-darwin versions, the repo commit

Managed dotfiles are skipped: a rebuild recreates them. The newest five
backups are kept (`BACKUP_KEEP=10 ./scripts/backup.sh` keeps more); only
its own timestamped folders count, so anything else you put in
`~/.dotfiles-backups` stays. Each has a README with the restore commands.

```bash
./scripts/backup.sh
```

It also runs on its own every Monday at 12:00 (launchd agent
`dotfiles-backup`, from `nix/home/backup.nix`; a sleeping Mac catches up
on wake), logging to `~/Library/Logs/dotfiles-backup.log`. Run that
agent now with
`launchctl kickstart gui/$(id -u)/org.nix-community.home.dotfiles-backup`.

Useful before a major flake update or experiment.

## `check-brew.sh`

Fails when a host declares a Homebrew cask or formula that Homebrew has
disabled. `brew bundle` can't install it, which aborts the activation
before home-manager runs — but only on a fresh machine (one that already
has it just says "Using"), and CI's fresh install drops casks. Asks the
Homebrew API; CI runs it on every push. Needs nix, jq, curl.

```bash
./scripts/check-brew.sh            # m5 and work
./scripts/check-brew.sh work
```

## `lint.sh`

nixfmt, statix, deadnix and shellcheck over the repo, plus a gitleaks
scan of the working tree (the repo is public); from the pre-commit hook
also of the staged changes, in CI also of every commit. Runs inside
`nix develop ./nix` on its own if the tools aren't on PATH.

```bash
./scripts/lint.sh
(cd nix && nix fmt)  # fixes what nixfmt flags (formats every .nix file)
```

The pre-commit hook in `.githooks/` runs it before every commit in
either dotfiles clone (`core.hooksPath`, set by the host's `git.nix`);
CI runs it too. Skip it once with `git commit --no-verify`.

## `ci-retry-starved.sh`

CI only: `.github/workflows/retry-starved.yml` calls it when a
fresh-install run fails, to re-run the jobs GitHub cancelled because no
hosted runner picked them up — and only when that is the run's sole
failure. See [`docs/ci.md`](../docs/ci.md#starved-jobs-are-re-run-once);
`tests/ci-retry.sh` covers it.

## When to use which

| Scenario | Script |
|---|---|
| Weekly housekeeping | `update.sh` |
| Something's broken | `check.sh`, then `update.sh` |
| About to try a big change | `backup.sh` first |
| Set up a new Mac | use `setup.sh` (root of repo), not these |
