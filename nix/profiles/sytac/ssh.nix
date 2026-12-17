# SSH to Sytac's Azure DevOps (docs/ssh.md). Azure DevOps takes only RSA
# keys, so this one is RSA, generated in the Proton Pass vault SSH-git next
# to the GitHub and GitLab keys; its public half is ./ssh/azure-devops.pub.
#
# In SSH-git so git can sign Sytac commits with it (./git.nix). Claude's
# Bash sandbox reaches that agent but not ssh.dev.azure.com, so pulls and
# pushes run in your own terminal.
{ ... }:

{
  dotfiles.ssh.hosts."ssh.dev.azure.com" = {
    publicKey = ./ssh/azure-devops.pub;
    git = true;
  };
}
