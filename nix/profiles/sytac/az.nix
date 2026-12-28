# The `az` launcher (system/bin/az.sh): the Azure CLI with the azure-devops
# extension, with telemetry and its per-command log files off, and on the hub
# the pod's Azure DevOps token as its PAT. Installed by this profile
# (packages.nix) and by the hub (nix/hub/default.nix); only the launcher is
# on PATH, never the bare CLI.
{ pkgs }:

let
  # The stock CLI, which cache.nixos.org has. azure-cli.withExtensions changes
  # its derivation, so Nix would build the whole CLI from source: minutes on
  # every hub image build (.github/workflows/check.yml fails on that).
  inherit (pkgs) azure-cli;
  azureDevops = azure-cli.extensions.azure-devops;

  # The folder withExtensions would make: one subfolder per extension, with
  # the wheel's packages. The extension's one dependency, distro, is already
  # in the CLI (azure-cli-core).
  extensionDir = pkgs.runCommand "azure-cli-extensions" { } ''
    mkdir -p $out/${azureDevops.pname}
    ln -s ${azureDevops}/${pkgs.python3.sitePackages}/* $out/${azureDevops.pname}/
  '';

  launcher = pkgs.writeShellApplication {
    name = "az";
    runtimeInputs = [ azure-cli ];
    runtimeEnv.AZURE_EXTENSION_DIR = "${extensionDir}";
    text = builtins.readFile ../../../system/bin/az.sh;
  };
in
# With the CLI's shell completions (bash, zsh, fish).
pkgs.symlinkJoin {
  name = "az";
  paths = [ launcher ];
  postBuild = "ln -s ${azure-cli}/share $out/share";
}
