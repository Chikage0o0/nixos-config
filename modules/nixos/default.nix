{ ... }:
{
  imports = [
    ../shared/options.nix
    ./core/base.nix
    ./core/assertions.nix
    ./boot/grub.nix
    ./users
    ./networking/base.nix
    ./services/cockpit.nix
    ./services/openssh.nix
    ./services/paseo.nix
    ./hardware/workstation.nix
    ./hardware/intel.nix
    ./hardware/amd.nix
    ./hardware/nvidia.nix
    ./containers/podman.nix
    ./containers/podman-quadlet.nix
    ./maintenance/nix-gc.nix
    ./maintenance/devenv-gc.nix
    ./maintenance/podman-image-gc.nix
    ./packages/system.nix
    ./i18n/chinese.nix
    ./desktop/plasma.nix
  ];
}
