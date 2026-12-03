{
  inputs,
  self,
}:
let
  lib = inputs.nixpkgs.lib;

  packageNames = packages: map lib.getName packages;

  mkEvalCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
    in
    pkgs.runCommand "${name}-eval"
      {
        # Force full system evaluation without making the check derivation depend
        # on the referenced .drv path being already valid in the local store.
        evaluatedSystem = builtins.unsafeDiscardStringContext config.config.system.build.toplevel.drvPath;
      }
      ''
        touch $out
      '';

  user = {
    name = "example";
    fullName = "Example User";
    email = "example@example.com";
    sshPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEexampleexampleexampleexampleexample";
  };

  base = {
    inherit user;
    stateVersion = "26.05";
    secrets.sops.enable = false;
    # NixOS 强制要求定义根文件系统；eval-only check 使用最小 mock
    extraModules = [
      {
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
      }
    ];
  };

  hosts = {
    example-wsl = base // {
      hostname = "example-wsl";
      profiles = [ "wsl-base" ];
      roles = [ ];
      machine.wsl.enable = true;
    };

    example-wsl-chinese = base // {
      hostname = "example-wsl-chinese";
      profiles = [ "wsl-base" ];
      roles = [ ];
      machine.wsl.enable = true;
      i18n.chinese.enable = true;
    };

    example-wsl-dev-container = base // {
      hostname = "example-wsl-dev-container";
      profiles = [ "wsl-base" ];
      roles = [
        "development"
        "fullstack-development"
        "ai-tooling"
        "container-host"
      ];
      machine.wsl.enable = true;
      extraModules = base.extraModules ++ [
        {
          home-manager.sharedModules = [
            {
              programs.omp.settings.startup.quiet = true;
            }
          ];
        }
      ];
    };

    example-server = base // {
      hostname = "example-server";
      profiles = [ "server-base" ];
      roles = [ "remote-admin" ];
      machine.boot.mode = "uefi";
    };

    example-server-dev-container = base // {
      hostname = "example-server-dev-container";
      profiles = [ "server-base" ];
      roles = [
        "development"
        "container-host"
      ];
      machine.boot.mode = "uefi";
    };

    example-workstation = base // {
      hostname = "example-workstation";
      profiles = [ "workstation-base" ];
      roles = [ "development" ];
      machine.boot.mode = "uefi";
    };

    example-workstation-ssh-agent = base // {
      hostname = "example-workstation-ssh-agent";
      profiles = [ "workstation-base" ];
      roles = [ "development" ];
      machine.boot.mode = "uefi";
      home.sshAgent.sopsSecrets = [ "ssh_private_key" ];
      secrets.sops = {
        enable = true;
        defaultFile = ../../example/my-host/hosts/workstation/secrets.yaml;
        ageKeyFile = "/tmp/example-age-key";
        secrets.ssh_private_key = {
          owner = user.name;
          mode = "0400";
        };
      };
    };

    example-intel-workstation = base // {
      hostname = "example-intel-workstation";
      profiles = [ "workstation-base" ];
      roles = [ "gpu-intel" ];
      machine.boot.mode = "uefi";
    };

    example-amd-workstation = base // {
      hostname = "example-amd-workstation";
      profiles = [ "workstation-base" ];
      roles = [ "gpu-amd" ];
      machine.boot.mode = "uefi";
    };

    example-intel-ai-workstation = base // {
      hostname = "example-intel-ai-workstation";
      profiles = [ "workstation-base" ];
      roles = [
        "gpu-intel"
        "ai-accelerated"
      ];
      machine.boot.mode = "uefi";
    };

    example-amd-ai-workstation = base // {
      hostname = "example-amd-ai-workstation";
      profiles = [ "workstation-base" ];
      roles = [
        "gpu-amd"
        "ai-accelerated"
      ];
      machine.boot.mode = "uefi";
    };

    example-gpu-workstation = base // {
      hostname = "example-gpu-workstation";
      roles = [
        "gpu-nvidia"
        "ai-accelerated"
      ];
      profiles = [ "workstation-base" ];
      machine.boot.mode = "uefi";
    };
  };
in
{
  inherit
    base
    hosts
    mkEvalCheck
    packageNames
    user
    ;
}
