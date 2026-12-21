# Sytac's Azure DevOps from the command line: `az` with the azure-devops
# extension, which T3 Code uses to open and follow pull requests in Sytac's
# repos. Sign in once with `az login` (docs/profiles.md).
{ pkgs, ... }:

{
  environment.systemPackages = [
    (pkgs.azure-cli.withExtensions [ pkgs.azure-cli.extensions.azure-devops ])
  ];
}
