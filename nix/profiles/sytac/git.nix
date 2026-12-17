# Sytac git identity: a repo with a remote on Azure DevOps
# (git@ssh.dev.azure.com:v3/…) commits as you at Sytac, wherever it is
# cloned, and signs with the Azure DevOps key (docs/ssh.md#commit-signing).
# Every other repo keeps the personal identity. The name and email are in
# ./identity.nix, shared with the hub.
{ ... }:

let
  identity = import ./identity.nix;
  key = ./ssh/azure-devops.pub;
in
{
  programs.git.includes = [
    {
      condition = "hasconfig:remote.*.url:git@ssh.dev.azure.com:v3/**";
      contents.user = identity // {
        signingKey = "${key}";
      };
    }
  ];

  dotfiles.git.allowedSigners.${identity.email} = key;
}
