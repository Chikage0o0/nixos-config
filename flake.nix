{
  description = "NixOS Config Library - Reusable modules for CUDA/TensorRT Dev";

  nixConfig = {
    extra-substituters = [
      "https://nix-community.cachix.org?priority=50"
      "https://cache.numtide.com?priority=70"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 上游只复用 NixOS/Home Manager 配置 Interface；设 flake = false 避免拖入其独立
    # nixpkgs/bun2nix/rust-overlay 依赖树。二进制包由 Numtide llm-agents.nix 缓存提供。
    omp = {
      url = "github:can1357/oh-my-pi/v18.11.1";
      flake = false;
    };
    # 上游没有版本 tag/release，只能跟随 main；不覆写该输入的 nixpkgs，
    # 避免改变已缓存的 derivation。
    llm-agents.url = "github:numtide/llm-agents.nix";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      ...
    }:
    let
      defaultOverlay = final: prev: {
        tabby = final.callPackage ./pkgs/tabby { };
      };
      ompModuleSelf = {
        packages = builtins.mapAttrs (_: pkgs: { default = pkgs.omp; }) inputs.llm-agents.packages;
      };
      platformLib = import ./lib { inherit inputs self; };
    in
    {
      overlays.default = defaultOverlay;

      # 导出 NixOS 模块
      nixosModules = {
        default = self.nixosModules.platform;
        platform =
          { lib, pkgs, ... }:
          {
            imports = [
              (import "${inputs.omp}/nix/nixos-module.nix" { self = ompModuleSelf; })
              ./modules/nixos
            ];
            programs.omp.package =
              lib.mkDefault
                inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp;
          };
        profiles = import ./profiles;
        roles = import ./roles;
        orangepi-zero3 = ./modules/nixos/boards/orangepi-zero3;
        orangepi-zero3-image = ./modules/nixos/boards/orangepi-zero3/image.nix;
        orangepi-zero3-cross-kernel = ./modules/nixos/boards/orangepi-zero3/cross-kernel.nix;
        podman-image-gc = ./modules/nixos/maintenance/podman-image-gc.nix;
        wsl = ./modules/nixos/hardware/wsl.nix;
      };

      # 导出 Home Manager 模块
      homeModules = {
        default = self.homeModules.platform;
        platform =
          { lib, pkgs, ... }:
          {
            imports = [
              (import "${inputs.omp}/nix/home-manager.nix" { self = ompModuleSelf; })
              ./modules/home
            ];
            programs.omp.package =
              lib.mkDefault
                inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp;
          };
      };

      # 导出自定义包
      packages =
        nixpkgs.lib.genAttrs
          [
            "x86_64-linux"
            "aarch64-linux"
          ]
          (
            system:
            let
              pkgs = import nixpkgs {
                inherit system;
                overlays = [ self.overlays.default ];
              };
            in
            {
              inherit (pkgs) tabby;
            }
          );

      # 导出格式化工具
      formatter = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ] (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);

      # 导出 eval 正确性 checks
      checks = import ./tests { inherit inputs self; };

      # 导出 lib 函数
      lib = platformLib;
    };
}
