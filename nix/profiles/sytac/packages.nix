# Sytac's Azure DevOps from the command line: `az` with the azure-devops
# extension, which T3 Code uses to open and follow pull requests in Sytac's
# repos. Sign in once with `az login` (docs/profiles.md). The launcher
# (az.nix) keeps az's telemetry and log files off, so it also runs in
# Claude's Bash sandbox.
{ pkgs, ... }:

{
  environment.systemPackages = [
    (import ./az.nix { inherit pkgs; })
  ];
}
