{
  inputs,
  self,
  fixtures,
}:
let
  lib = inputs.nixpkgs.lib;
  inherit (fixtures) base hosts packageNames;

  mkWorkstationGraphicsBaseCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      cfg = config.config;
      passes =
        cfg.hardware.enableRedistributableFirmware
        && cfg.hardware.graphics.enable
        && cfg.hardware.graphics.enable32Bit;
    in
    pkgs.runCommand "${name}-workstation-graphics-base"
      {
        pass = if passes then "1" else "0";
        firmware = if cfg.hardware.enableRedistributableFirmware then "1" else "0";
        graphics = if cfg.hardware.graphics.enable then "1" else "0";
        graphics32 = if cfg.hardware.graphics.enable32Bit then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected workstation graphics base for ${name}." >&2
          echo "firmware=$firmware" >&2
          echo "graphics=$graphics" >&2
          echo "graphics32=$graphics32" >&2
          exit 1
        fi
        touch $out
      '';

  mkHeadlessGraphicsRegistrationCheck =
    system: name: host: expectedRegistered:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      cfg = (self.lib.mkHost (host // { inherit system; })).config;
      registration =
        cfg.systemd.tmpfiles.settings.graphics-driver."/run/opengl-driver"."L+".argument or null;
      passes =
        (registration != null) == expectedRegistered
        && !cfg.platform.desktop.enable
        && !cfg.services.xserver.enable;
    in
    pkgs.runCommand "${name}-headless-graphics-registration"
      {
        pass = if passes then "1" else "0";
        graphicsDriverRoot = if registration == null then "" else registration;
        registered = if expectedRegistered then "1" else "0";
        intelVideo = if cfg.platform.machine.gpu.intel.enable then "1" else "0";
        amdGraphics = if cfg.platform.machine.gpu.amd.enable then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "无桌面图形注册契约不符：${name}，driverRoot=$graphicsDriverRoot" >&2
          exit 1
        fi
        if [[ "$registered" == 1 ]]; then
          test -s "$graphicsDriverRoot/share/glvnd/egl_vendor.d/50_mesa.json"
          test -d "$graphicsDriverRoot/lib/dri"
          test -d "$graphicsDriverRoot/share/vulkan/icd.d"
          if [[ "$intelVideo" == 1 ]]; then
            test -e "$graphicsDriverRoot/lib/dri/iHD_drv_video.so"
          fi
          if [[ "$amdGraphics" == 1 ]]; then
            test -e "$graphicsDriverRoot/lib/dri/radeonsi_dri.so"
          fi
        else
          test -z "$graphicsDriverRoot"
        fi
        touch $out
      '';

  mkGpuLayeringCheck =
    system: name: host: expected:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      cfg = config.config;
      gpuCfg = cfg.platform.machine.gpu;
      graphicsPkgNames = packageNames (cfg.hardware.graphics.extraPackages or [ ]);
      systemPkgNames = packageNames (cfg.environment.systemPackages or [ ]);
      videoDrivers = cfg.services.xserver.videoDrivers or [ ];
      passes =
        gpuCfg.intel.enable == expected.intel
        && gpuCfg.amd.enable == expected.amd
        && gpuCfg.nvidia.enable == expected.nvidia
        && cfg.hardware.graphics.enable == expected.graphics
        && cfg.hardware.graphics.enable32Bit == expected.graphics32
        && (cfg.hardware.amdgpu.initrd.enable or false) == expected.amdgpuInitrd
        && (cfg.hardware.amdgpu.opencl.enable or false) == expected.amdgpuOpencl
        && (cfg.hardware.nvidia-container-toolkit.enable or false) == expected.nvidiaToolkit
        && lib.all (pkg: lib.elem pkg graphicsPkgNames) expected.graphicsPackages
        && lib.all (pkg: lib.elem pkg systemPkgNames) expected.systemPackages
        && lib.all (driver: lib.elem driver videoDrivers) expected.videoDrivers;
    in
    pkgs.runCommand "${name}-gpu-layering"
      {
        pass = if passes then "1" else "0";
        graphicsPackages = lib.concatStringsSep "," graphicsPkgNames;
        systemPackages = lib.concatStringsSep "," systemPkgNames;
        drivers = lib.concatStringsSep "," videoDrivers;
        intel = if gpuCfg.intel.enable then "1" else "0";
        amd = if gpuCfg.amd.enable then "1" else "0";
        nvidia = if gpuCfg.nvidia.enable then "1" else "0";
        graphics = if cfg.hardware.graphics.enable then "1" else "0";
        graphics32 = if cfg.hardware.graphics.enable32Bit then "1" else "0";
        amdgpuInitrd = if (cfg.hardware.amdgpu.initrd.enable or false) then "1" else "0";
        amdgpuOpencl = if (cfg.hardware.amdgpu.opencl.enable or false) then "1" else "0";
        nvidiaToolkit = if (cfg.hardware.nvidia-container-toolkit.enable or false) then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected GPU layering for ${name}." >&2
          echo "intel=$intel amd=$amd nvidia=$nvidia" >&2
          echo "graphics=$graphics graphics32=$graphics32" >&2
          echo "amdgpuInitrd=$amdgpuInitrd amdgpuOpencl=$amdgpuOpencl nvidiaToolkit=$nvidiaToolkit" >&2
          echo "graphicsPackages=$graphicsPackages" >&2
          echo "systemPackages=$systemPackages" >&2
          echo "drivers=$drivers" >&2
          exit 1
        fi
        touch $out
      '';
in
system: {
  example-workstation-graphics-base =
    mkWorkstationGraphicsBaseCheck system "example-intel-workstation"
      hosts.example-intel-workstation;

  example-server-headless-graphics = mkHeadlessGraphicsRegistrationCheck system "example-server"
    (hosts.example-server // { roles = [ ]; }) false;

  example-generic-headless-graphics = mkHeadlessGraphicsRegistrationCheck system "example-cpu-only"
    (base // {
      hostname = "example-cpu-only";
      profiles = [ "generic-linux" ];
      roles = [ ];
      extraModules = base.extraModules ++ [ { hardware.cpu.amd.updateMicrocode = true; } ];
    }) false;

  example-intel-server-headless-graphics = mkHeadlessGraphicsRegistrationCheck system "example-intel-server"
    (hosts.example-server // { roles = [ "gpu-intel" ]; }) true;

  example-amd-server-headless-graphics = mkHeadlessGraphicsRegistrationCheck system "example-amd-server"
    (hosts.example-server // { roles = [ "gpu-amd" ]; }) true;

  example-workstation-no-gpu-graphics = mkHeadlessGraphicsRegistrationCheck system "example-workstation-no-gpu"
    (hosts.example-workstation // {
      roles = [ ];
      extraModules = hosts.example-workstation.extraModules ++ [ { platform.desktop.enable = false; } ];
    }) false;

  example-server-graphics-opt-out = mkHeadlessGraphicsRegistrationCheck system "example-server-opt-out"
    (hosts.example-server // {
      roles = [ "gpu-intel" ];
      extraModules = hosts.example-server.extraModules ++ [ { hardware.graphics.enable = false; } ];
    }) false;

  example-wsl-native-graphics-excluded =
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      wslWithGpu = self.lib.mkHost (
        hosts.example-wsl
        // {
          inherit system;
          roles = [
            "gpu-intel"
            "gpu-amd"
          ];
        }
      );
      defFiles = map (d: d.file) wslWithGpu.options.hardware.graphics.enable.definitionsWithLocations;
      fromVendorModule = lib.any (
        f: lib.hasSuffix "/modules/nixos/hardware/intel.nix" f || lib.hasSuffix "/modules/nixos/hardware/amd.nix" f
      ) defFiles;
      # 若禁用 nixos-wsl 自身桥接，gpu-intel/gpu-amd 也不得替 WSL 启用 /run/opengl-driver。
      wslBridgeOffCfg =
        (self.lib.mkHost (
          hosts.example-wsl
          // {
            inherit system;
            roles = [
              "gpu-intel"
              "gpu-amd"
            ];
            extraModules = hosts.example-wsl.extraModules ++ [
              { wsl.enable = lib.mkForce false; }
            ];
          }
        )).config;
      bridgeOffRoot =
        wslBridgeOffCfg.systemd.tmpfiles.settings.graphics-driver."/run/opengl-driver"."L+".argument or null;
      passes = (!fromVendorModule) && (bridgeOffRoot == null);
    in
    pkgs.runCommand "example-wsl-native-graphics-excluded"
      {
        pass = if passes then "1" else "0";
        defFilesText = lib.concatStringsSep "," defFiles;
        bridgeOffRootText = if bridgeOffRoot == null then "" else bridgeOffRoot;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "WSL GPU 模块不应替 WSL 启用原生图形注册：defs=$defFilesText bridgeOffRoot=$bridgeOffRootText" >&2
          exit 1
        fi
        touch $out
      '';

  example-intel-workstation-gpu =
    mkGpuLayeringCheck system "example-intel-workstation" hosts.example-intel-workstation
      {
        intel = true;
        amd = false;
        nvidia = false;
        graphics = true;
        graphics32 = true;
        amdgpuInitrd = false;
        amdgpuOpencl = false;
        nvidiaToolkit = false;
        graphicsPackages = [
          "intel-media-driver"
          "intel-vaapi-driver"
          "vpl-gpu-rt"
        ];
        systemPackages = [ ];
        videoDrivers = [ ];
      };

  example-amd-workstation-gpu =
    mkGpuLayeringCheck system "example-amd-workstation" hosts.example-amd-workstation
      {
        intel = false;
        amd = true;
        nvidia = false;
        graphics = true;
        graphics32 = true;
        amdgpuInitrd = true;
        amdgpuOpencl = false;
        nvidiaToolkit = false;
        graphicsPackages = [ ];
        systemPackages = [ ];
        videoDrivers = [ ];
      };

  example-intel-ai-workstation-gpu =
    mkGpuLayeringCheck system "example-intel-ai-workstation" hosts.example-intel-ai-workstation
      {
        intel = true;
        amd = false;
        nvidia = false;
        graphics = true;
        graphics32 = true;
        amdgpuInitrd = false;
        amdgpuOpencl = false;
        nvidiaToolkit = false;
        graphicsPackages = [
          "intel-media-driver"
          "intel-vaapi-driver"
          "vpl-gpu-rt"
        ];
        systemPackages = [
          "openvino"
          "intel-compute-runtime"
        ];
        videoDrivers = [ ];
      };

  example-amd-ai-workstation-gpu =
    mkGpuLayeringCheck system "example-amd-ai-workstation" hosts.example-amd-ai-workstation
      {
        intel = false;
        amd = true;
        nvidia = false;
        graphics = true;
        graphics32 = true;
        amdgpuInitrd = true;
        amdgpuOpencl = true;
        nvidiaToolkit = false;
        graphicsPackages = [ ];
        systemPackages = [ "rocminfo" ];
        videoDrivers = [ ];
      };

  example-gpu-workstation-ai-layering =
    mkGpuLayeringCheck system "example-gpu-workstation" hosts.example-gpu-workstation
      {
        intel = false;
        amd = false;
        nvidia = true;
        graphics = true;
        graphics32 = true;
        amdgpuInitrd = false;
        amdgpuOpencl = false;
        nvidiaToolkit = true;
        graphicsPackages = [ ];
        systemPackages = [ "cuda-merged" ];
        videoDrivers = [ "nvidia" ];
      };
}
