# Home-manager configuration for the always-on Linux T3 hub pod.
#
# Lives outside nix/hosts/ because flake.nix turns every folder there into a
# nix-darwin configuration. Combined with nix/home/claude-code.nix and
# nix/home/agent-workflow.nix in flake.nix's homeConfigurations.hub output.
{ pkgs, ... }:

let
  # Implements the git-credential protocol on `get` using scoped tokens from
  # the pod's environment (never written to disk, no SSH keys). Prints nothing
  # when the operation isn't `get`, the protocol isn't HTTPS, the host isn't
  # recognized, or the token env var is unset/empty, so git falls through.
  gitCredentialHelper = pkgs.writeShellScript "git-credential-env" ''
    [ "''${1:-}" = get ] || exit 0
    protocol=""
    host=""
    while IFS='=' read -r key value || [ -n "$key" ]; do
      [ -z "$key" ] && break
      case "$key" in
        protocol) protocol="$value" ;;
        host) host="$value" ;;
      esac
    done
    if [ -n "$protocol" ] && [ "$protocol" != https ]; then
      exit 0
    fi
    case "$host" in
      github.com)
        [ -n "''${GITHUB_TOKEN:-}" ] || exit 0
        printf 'username=x-access-token\npassword=%s\n' "$GITHUB_TOKEN"
        ;;
      gitlab.com)
        [ -n "''${GITLAB_TOKEN:-}" ] || exit 0
        printf 'username=oauth2\npassword=%s\n' "$GITLAB_TOKEN"
        ;;
    esac
  '';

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
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "yvan";
        email = "yvanstemmerik@gmail.com";
      };
      credential."https://github.com".helper = "${gitCredentialHelper}";
      credential."https://gitlab.com".helper = "${gitCredentialHelper}";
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
