# Profile: sytac — Sytac's own internal projects on a personal Mac, for the
# bench between clients: the Azure DevOps SSH key from the Proton Pass vault
# SSH-git and the Sytac git identity in Sytac repos. An add-on to
# `personal` (its key needs personal's SSH-git agent); never on a client Mac.
{
  homeModules = [
    ./ssh.nix
    ./git.nix
  ];
}
