# User-level (home-manager) configuration entry point.
#
# Anything that lives in $HOME — shell config, dotfiles, per-user
# programs — is configured here. System-level config (packages,
# homebrew, system defaults) stays in nix/modules/.
#
# `home.username` and `home.homeDirectory` are derived from
# users.users.<name>.home in the host descriptor (see hosts/m5/default.nix).
{ ... }:

{
  # What differs per role (Claude Code's backend, git identity) comes from
  # the host's profiles (nix/profiles/), which set the options these declare.
  imports = [
    ./files.nix
    ./git.nix
    ./zsh.nix
    ./mise.nix
    ./secrets.nix
    ./claude-code.nix
    ./agent-workflow.nix
    ./codemem.nix
    ./ssh.nix
    ./sandbox-git.nix
    ./backup.nix
  ];

  # First state version we ship under home-manager. Don't change without
  # reading the home-manager release notes for the new value.
  home.stateVersion = "25.11";
}
