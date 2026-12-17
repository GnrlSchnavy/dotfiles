# Sytac git identity: a repo with a remote on Azure DevOps
# (git@ssh.dev.azure.com:v3/…) commits as you at Sytac, wherever it is
# cloned, and signs with the Azure DevOps key (docs/ssh.md#commit-signing).
# Every other repo keeps the personal identity.
{ ... }:

let
  email = "yvan.stemmerik@sytac.io";
  key = ./ssh/azure-devops.pub;
in
{
  programs.git.includes = [
    {
      condition = "hasconfig:remote.*.url:git@ssh.dev.azure.com:v3/**";
      contents.user = {
        name = "Yvan Stemmerik";
        inherit email;
        signingKey = "${key}";
      };
    }
  ];

  dotfiles.git.allowedSigners.${email} = key;
}
