{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.platform.machine;
in
{
  config = lib.mkMerge [
    (lib.mkIf (cfg.class == "workstation") {
      hardware.enableRedistributableFirmware = lib.mkDefault true;
      hardware.graphics.enable32Bit = lib.mkDefault true;
    })

    (lib.mkIf (cfg.class == "workstation" && pkgs.stdenv.hostPlatform.isx86_64) {
      hardware.cpu.intel.updateMicrocode = lib.mkDefault true;
      hardware.cpu.amd.updateMicrocode = lib.mkDefault true;
    })

    (lib.mkIf cfg.powerProfiles.enable {
      services.power-profiles-daemon.enable = true;
    })

    (lib.mkIf cfg.brightness.enable {
      environment.systemPackages = [ pkgs.brightnessctl ];
    })
  ];
}
