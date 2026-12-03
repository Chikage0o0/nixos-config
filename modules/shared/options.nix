{
  lib,
  ...
}:
let
  inherit (lib) mkOption types;
in
{
  options.platform = {
    profiles = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "当前 host 启用的 profile 名称列表。";
    };

    roles = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "当前 host 启用的 role 名称列表。";
    };

    stateVersion = mkOption {
      type = types.str;
      default = "26.05";
      description = "NixOS 与 Home Manager 的 stateVersion。";
    };

    timezone = mkOption {
      type = types.str;
      default = "Asia/Shanghai";
      description = "系统时区。";
    };

    locale = mkOption {
      type = types.str;
      default = "zh_CN.UTF-8";
      description = "系统语言/区域设置。";
    };

    i18n.chinese.enable = mkOption {
      type = types.bool;
      default = false;
      description = "是否显式启用系统级中文 locale、中文字体与 fontconfig 回退规则。桌面 workstation 会自动启用；WSL 需按 host 单独开启。";
    };

    user = {
      name = mkOption {
        type = types.str;
        description = "主用户名。";
        example = "chikage";
      };

      fullName = mkOption {
        type = types.str;
        description = "用户全名，用于 Git 等用户态工具。";
        example = "Chikage";
      };

      email = mkOption {
        type = types.str;
        description = "用户邮箱，用于 Git 等用户态工具。";
        example = "user@example.com";
      };

      sshPublicKey = mkOption {
        type = types.str;
        description = "主用户 SSH 公钥。";
        example = "ssh-ed25519 AAAA... user@host";
      };
    };

    machine = {
      overseas = mkOption {
        type = types.bool;
        default = false;
        description = "是否为境外网络环境（影响服务端网络 sysctl 调优等；镜像源策略由 platform.mirrors.profile 独立控制）。";
      };

      class = mkOption {
        type = types.enum [
          "wsl"
          "workstation"
          "server"
          "generic"
        ];
        default = "generic";
        description = "机器形态，不表达工具能力。";
      };

      wsl.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用 WSL 机器形态约束。";
      };

      boot = {
        mode = mkOption {
          type = types.enum [
            "uefi"
            "bios"
            "extlinux"
          ];
          default = "uefi";
          description = "非 WSL 主机的启动模式：UEFI/BIOS 使用 GRUB，extlinux 使用通用 Extlinux 引导配置。";
        };

        grubDevice = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "传统 BIOS 模式下 GRUB 的安装目标磁盘路径。";
          example = "/dev/disk/by-id/wwn-0x500001234567890a";
        };
      };

      gpu = {
        intel.enable = mkOption {
          type = types.bool;
          default = false;
          description = "是否启用 Intel GPU 的基础图形/视频驱动能力。AI/计算运行时由 ai-accelerated 叠加。";
        };

        amd.enable = mkOption {
          type = types.bool;
          default = false;
          description = "是否启用 AMD GPU 的基础图形/视频驱动能力。AI/计算运行时由 ai-accelerated 叠加。";
        };

        nvidia.enable = mkOption {
          type = types.bool;
          default = false;
          description = "是否启用 NVIDIA GPU 的基础图形/视频驱动能力。CUDA 等 AI/计算运行时由 ai-accelerated 叠加。";
        };
      };

      powerProfiles.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用通用电源/性能档位切换。";
      };

      brightness.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否安装内置屏幕与标准背光设备亮度控制工具。";
      };
    };

    mirrors = {
      profile = mkOption {
        type = types.enum [
          "upstream"
          "cn"
        ];
        default = "upstream";
        description = "Nix 二进制缓存与开发包管理器镜像策略：upstream 使用上游默认源，cn 启用国内镜像加速。";
      };
    };

    desktop = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用图形桌面环境。";
      };

      environment = mkOption {
        type = types.enum [ "plasma" ];
        default = "plasma";
        description = "桌面环境。第一版只支持 KDE Plasma。";
      };

      apps.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用日常完整桌面应用集、应用分发工具，以及 Kitty/mpv Home Manager 配置。中文 locale 与中文字体由独立 i18n 模块启用；workstation 桌面会自动开启，WSL 需按 host 显式设置。";
      };
    };

    nix.maxJobs = mkOption {
      type = types.either types.int (types.enum [ "auto" ]);
      default = "auto";
      description = "Nix 最大并行构建数。";
    };

    networking = {
      extraHosts = mkOption {
        type = types.attrsOf (types.listOf types.str);
        default = { };
        description = "额外的 /etc/hosts 映射。";
      };

    };

    services = {
      openssh.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用 OpenSSH。";
      };

      cockpit = {
        enable = mkOption {
          type = types.bool;
          default = false;
          description = "是否启用 Cockpit。";
        };

        extraOrigins = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "额外允许的 Cockpit Web origin。";
        };
      };
    };

    containers.podman.enable = mkOption {
      type = types.bool;
      default = false;
      description = "是否启用 Podman 与 Docker CLI 兼容层。";
    };

    home = {
      git.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用 Git 用户配置。";
      };

      shell.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用交互式 shell 基础配置、Tabby 当前目录上报、starship、direnv 与 SSH 用户配置。";
      };

      cliTools.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用现代 CLI 工具。";
      };

      direnv = {
        whitelistPrefixes = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "视为可信、免手动 `direnv allow` 的目录前缀列表（相对路径自动基于用户家目录展开，绝对路径保持原样）。";
        };
      };

      sshAgent = {
        enable = mkOption {
          type = types.bool;
          default = true;
          description = "是否启用会话级 OpenSSH agent 集成。";
        };

        sopsSecrets = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "登录后自动加载到 ssh-agent 的 sops secret 名称列表。";
        };
      };
    };

    development = {
      fullstack.enable = mkOption {
        type = types.bool;
        default = false;
        description = "是否启用全栈开发工具包。";
      };
    };

    packages = {
      system.extra = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "额外系统包。";
      };

      home.extra = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "额外 Home Manager 用户包。";
      };
    };
  };
}
