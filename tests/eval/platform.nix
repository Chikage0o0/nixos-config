{
  inputs,
  self,
  fixtures,
}:
let
  lib = inputs.nixpkgs.lib;
  inherit (fixtures) hosts;

  mkWslRuntimeCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      cfg = (self.lib.mkHost (host // { inherit system; })).config;
      userGroups = cfg.users.users.${host.user.name}.extraGroups or [ ];
      passes =
        cfg.wsl.enable
        && cfg.wsl.defaultUser == host.user.name
        && cfg.wsl.interop.register
        && lib.elem "dialout" userGroups
        && builtins.hasAttr "fixWslgRuntimeMounts" cfg.system.activationScripts;
    in
    pkgs.runCommand "${name}-wsl-runtime" { pass = if passes then "1" else "0"; } ''
      if [[ "$pass" != 1 ]]; then
        echo "Expected public WSL runtime defaults for ${name}." >&2
        exit 1
      fi
      touch $out
    '';

  mkMirrorsProfileCheck =
    system: name: host: expectCn:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      cfg = (self.lib.mkHost (host // { inherit system; })).config;
      homeCfg = cfg.home-manager.users.${host.user.name};
      substituters = cfg.nix.settings.substituters or [ ];
      hasTuna = lib.any (url: lib.hasInfix "mirrors.tuna.tsinghua.edu.cn" url) substituters;
      hasSjtu = lib.any (url: lib.hasInfix "mirror.sjtu.edu.cn" url) substituters;
      hasUstc = lib.any (url: lib.hasInfix "mirrors.ustc.edu.cn" url) substituters;
      hasPipCn = (homeCfg.home.sessionVariables.PIP_INDEX_URL or "") != "";
      passes = (hasTuna == expectCn) && (hasSjtu == expectCn) && (!hasUstc) && (hasPipCn == expectCn);
    in
    pkgs.runCommand "${name}-mirrors-profile"
      {
        pass = if passes then "1" else "0";
        expect = if expectCn then "cn" else "upstream";
        tuna = if hasTuna then "1" else "0";
        sjtu = if hasSjtu then "1" else "0";
        ustc = if hasUstc then "1" else "0";
        pipCn = if hasPipCn then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Unexpected mirrors.profile behavior for ${name}: expect=$expect tuna=$tuna sjtu=$sjtu ustc=$ustc pipCn=$pipCn" >&2
          exit 1
        fi
        touch $out
      '';

  mkMaintenanceAndDirenvCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      cfg = (self.lib.mkHost (host // { inherit system; })).config;
      homeCfg = cfg.home-manager.users.${host.user.name};
      prefixes = homeCfg.programs.direnv.config.whitelist.prefix or [ ];
      passes =
        cfg.nix.gc.automatic
        && cfg.services.devenvGc.enable
        && builtins.hasAttr "devenv-gc" cfg.systemd.timers
        && cfg.services.podmanImageGc.enable
        && builtins.hasAttr "podman-image-gc" cfg.systemd.timers
        && prefixes == [
          "/home/${host.user.name}/projects"
          "/opt/trusted"
        ];
    in
    pkgs.runCommand "${name}-maintenance-direnv"
      {
        pass = if passes then "1" else "0";
        prefixesText = lib.concatStringsSep "," prefixes;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Unexpected maintenance/direnv wiring for ${name}: prefixes=$prefixesText" >&2
          exit 1
        fi
        touch $out
      '';

  mkPaseoServiceCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      cfg = (self.lib.mkHost (host // { inherit system; })).config;
      service = cfg.systemd.services.paseo-server or { };
      passes =
        cfg.services.paseo-server.enable
        && (service.restartIfChanged or true) == false
        && (service.serviceConfig.User or "") == host.user.name
        && (service.environment.PASEO_LISTEN or "") == "127.0.0.1:6767";
    in
    pkgs.runCommand "${name}-paseo-service" { pass = if passes then "1" else "0"; } ''
      if [[ "$pass" != 1 ]]; then
        echo "Unexpected paseo-server configuration for ${name}." >&2
        exit 1
      fi
      touch $out
    '';
  mkBoardsAndExportsCheck =
    system:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      opiCfg =
        (self.lib.mkHost {
          hostname = "example-opi";
          system = "aarch64-linux";
          user = {
            name = "example";
            fullName = "Example User";
            email = "example@example.com";
            sshPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExampleKeyForEvalCheckOnly0000000000000000 example@example";
          };
          profiles = [ "server-base" ];
          machine.boot.mode = "extlinux";
          hardwareModules = [ self.nixosModules.orangepi-zero3 ];
          extraModules = [
            {
              fileSystems."/" = {
                device = "/dev/disk/by-label/NIXOS_SD";
                fsType = "ext4";
              };
            }
          ];
        }).config;
      hasExports =
        builtins.hasAttr "orangepi-zero3" self.nixosModules
        && builtins.hasAttr "orangepi-zero3-image" self.nixosModules
        && builtins.hasAttr "orangepi-zero3-cross-kernel" self.nixosModules
        && builtins.hasAttr "podman-image-gc" self.nixosModules
        && builtins.isFunction (self.lib.boards.orangepiZero3.mkNativeImage or null)
        && builtins.isFunction (self.lib.containers.archiveUpdate or null)
        && builtins.isFunction (self.lib.containers.blueGreenStart or null)
        && builtins.isFunction (self.lib.containers.imageCondition or null);
      passes =
        hasExports
        && opiCfg.boot.loader.generic-extlinux-compatible.enable
        && !opiCfg.boot.loader.grub.enable
        && lib.elem "uwe5622_bsp_sdio" opiCfg.boot.kernelModules;
    in
    pkgs.runCommand "example-boards-and-exports" { pass = if passes then "1" else "0"; } ''
      if [[ "$pass" != 1 ]]; then
        echo "Expected boards/containers exports and orangepi-zero3 eval check to pass." >&2
        exit 1
      fi
      touch $out
    '';
in
system: {
  example-wsl-runtime = mkWslRuntimeCheck system "example-wsl" hosts.example-wsl;

  example-mirrors-upstream-default =
    mkMirrorsProfileCheck system "example-server-upstream" hosts.example-server false;

  example-mirrors-cn-opt-in =
    mkMirrorsProfileCheck system "example-server-cn"
      (hosts.example-server // { mirrors.profile = "cn"; })
      true;

  example-maintenance-and-direnv =
    mkMaintenanceAndDirenvCheck system "example-server-dev-container"
      (
        hosts.example-server-dev-container
        // {
          home.direnv.whitelistPrefixes = [
            "projects"
            "/opt/trusted"
          ];
        }
      );

  example-paseo-service =
    mkPaseoServiceCheck system "example-server-paseo"
      (
        hosts.example-server
        // {
          extraModules = hosts.example-server.extraModules ++ [
            { services.paseo-server.enable = true; }
          ];
        }
      );

  example-boards-and-exports = mkBoardsAndExportsCheck system;
}
