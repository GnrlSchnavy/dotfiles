# m5 (32 GB) gives the Colima VM 12 GB instead of the dev profile's 6.
# amd64 images (the T3 hub's) build under qemu emulation here, and 6 GB ran
# out while building the hub's home-manager closure: the OOM killer took
# shellcheck. The new size applies on the VM's next start (`colima restart`).
{ ... }:

{
  services.colima.profiles.default.settings.memory = 12;
}
