{
  inputs,
  self,
}:
let
  systems = [ "x86_64-linux" ];
  lib = inputs.nixpkgs.lib;
  fixtures = import ./eval/fixtures.nix { inherit inputs self; };
  bootChecks = import ./eval/boot.nix { inherit inputs self fixtures; };
  desktopChecks = import ./eval/desktop.nix { inherit inputs self fixtures; };
  gpuChecks = import ./eval/gpu.nix { inherit inputs self fixtures; };
  platformChecks = import ./eval/platform.nix { inherit inputs self fixtures; };
in
lib.genAttrs systems (
  system:
  lib.mapAttrs' (name: host: lib.nameValuePair name (fixtures.mkEvalCheck system name host)) fixtures.hosts
  // bootChecks system
  // desktopChecks system
  // gpuChecks system
  // platformChecks system
)
