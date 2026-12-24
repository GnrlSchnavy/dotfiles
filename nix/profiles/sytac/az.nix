# The `az` launcher (system/bin/az.sh): the Azure CLI with the azure-devops
# extension, with telemetry and its per-command log files off, and on the hub
# the pod's Azure DevOps token as its PAT. Installed by this profile
# (packages.nix) and by the hub (nix/hub/default.nix); only the launcher is
# on PATH, never the bare CLI.
{ pkgs }:

let
  azureCli = pkgs.azure-cli.withExtensions [ pkgs.azure-cli.extensions.azure-devops ];

  launcher = pkgs.writeShellApplication {
    name = "az";
    runtimeInputs = [ azureCli ];
    text = builtins.readFile ../../../system/bin/az.sh;
  };
in
# With the CLI's shell completions (bash, zsh, fish).
pkgs.symlinkJoin {
  name = "az";
  paths = [ launcher ];
  postBuild = "ln -s ${azureCli}/share $out/share";
}
