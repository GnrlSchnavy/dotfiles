# Home-manager configuration for the always-on Linux T3 hub pod.
#
# Lives outside nix/hosts/ because flake.nix turns every folder there into a
# nix-darwin configuration. Combined with nix/home/claude-code.nix and
# nix/home/agent-workflow.nix in flake.nix's homeConfigurations.hub output.
{ lib, pkgs, ... }:

let
  # Answers git's credential `get` for GitHub, GitLab and Sytac's Azure DevOps
  # from scoped tokens in the pod's environment (never written to disk, no SSH
  # keys); silent otherwise, so git falls through (tests/git-credential-env.sh).
  gitCredentialHelper = pkgs.writeShellApplication {
    name = "git-credential-env";
    text = builtins.readFile ../../system/bin/git-credential-env.sh;
  };

  # core.sshCommand: the hub has no SSH, so an SSH remote fails at once with
  # the HTTPS form to use instead of hanging on the blocked port 22
  # (tests/git-ssh-unavailable.sh).
  gitSshUnavailable = pkgs.writeShellApplication {
    name = "git-ssh-unavailable";
    text = builtins.readFile ../../system/bin/git-ssh-unavailable.sh;
  };

  # Sytac's identity, shared with the laptop's sytac profile.
  sytac = import ../profiles/sytac/identity.nix;

  # `az` for Sytac's pull requests, shared with the laptop's sytac profile.
  # The launcher hands the pod's AZURE_DEVOPS_TOKEN to the azure-devops
  # extension as its PAT (no `az login` on the hub) and keeps az's telemetry
  # and log files off (system/bin/az.sh; tests/az.sh).
  az = import ../profiles/sytac/az.nix { inherit pkgs; };

  # Claude Code on DeepSeek through DeepInfra: the Binary path of the hub's
  # "DeepSeek (DeepInfra)" T3 provider instance. Takes the key from the
  # pod's DEEPINFRA_API_KEY, maps every model slot to DeepSeek and drops the
  # subscription token (see the script; tests/claude-deepinfra.sh).
  claudeDeepinfra = pkgs.writeShellApplication {
    name = "claude-deepinfra";
    text = builtins.readFile ../../system/bin/claude-deepinfra.sh;
  };
in
{
  home = {
    username = "agent";
    homeDirectory = "/home/agent";
    # Matches nix/home/default.nix.
    stateVersion = "25.11";

    # gh reads GH_TOKEN/GITHUB_TOKEN and glab reads GITLAB_TOKEN from the env.
    # The Kubernetes tools are for offline work on GitOps repos (template-flux):
    # build, lint, schema-check, seal with the repo's public cert, scan for
    # secrets. The hub has no cluster credentials and its network policy
    # blocks the API, so kubectl here never reaches the cluster.
    packages = [
      az
      claudeDeepinfra
      pkgs.gh
      pkgs.glab
      pkgs.kubectl
      pkgs.kustomize
      pkgs.kubeseal
      pkgs.kubeconform
      pkgs.yamllint
      pkgs.gitleaks
    ];
  };

  # Claude Code's Bash sandbox is off on the hub: the pod itself is the
  # isolation boundary, and Linux sandboxing (bubblewrap) requires user
  # namespaces that the unprivileged pod lacks.
  dotfiles.claude.settings.set.sandbox.enabled = false;

  # Personal `orchestrate` skill only — no vault skills and no codemem lane.
  dotfiles.claude.skills = [ ../../system/claude-personal/skills ];

  # No Docker on the hub: Docker-backed tests run in the repo's CI, which
  # the agents push to and read themselves (glab/gh with the env tokens).
  dotfiles.claude.instructions = [ ../../system/claude-hub/hub.md ];

  # Personal git identity (same as nix/home/git.nix) without macOS/Proton Pass
  # SSH pieces. Remotes use HTTPS authenticated through scoped env tokens.
  # Repos with a remote on Sytac's Azure DevOps commit as Sytac (unsigned:
  # the hub holds no keys); clone them with their HTTPS URL, since the SSH
  # form can't be rewritten (it lacks the `_git` segment).
  programs.git = {
    enable = true;
    includes =
      map
        (url: {
          condition = "hasconfig:remote.*.url:${url}";
          contents.user = sytac;
        })
        [
          "https://dev.azure.com/**"
          "https://*@dev.azure.com/**"
        ];
    settings = {
      user = {
        name = "yvan";
        email = "yvanstemmerik@gmail.com";
      };
      credential."https://github.com".helper = lib.getExe gitCredentialHelper;
      credential."https://gitlab.com".helper = lib.getExe gitCredentialHelper;
      # Sytac's Azure DevOps (AZURE_DEVOPS_TOKEN); also matches
      # https://<org>@dev.azure.com/… remotes.
      credential."https://dev.azure.com".helper = lib.getExe gitCredentialHelper;
      core.sshCommand = lib.getExe gitSshUnavailable;
      # The hub has no SSH keys: rewrite SSH-style remotes (as cloned on the
      # Macs) to HTTPS so they reach the token credential helper unchanged.
      url."https://github.com/".insteadOf = [
        "git@github.com:"
        "ssh://git@github.com/"
      ];
      url."https://gitlab.com/".insteadOf = [
        "git@gitlab.com:"
        "ssh://git@gitlab.com/"
      ];
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      merge.conflictstyle = "diff3";
      diff.algorithm = "histogram";
      rerere.enabled = true;
    };
    ignores = [
      ".DS_Store"
      "._*"
      ".idea/"
      ".vscode/"
      "*.swp"
      "*.swo"
      "*~"
      ".env"
      ".env.local"
      ".env.*.local"
      "*.un~"
      "**/.claude/settings.local.json"
      "**/CLAUDE.local.md"
    ];
  };
}
