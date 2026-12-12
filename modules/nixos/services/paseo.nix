{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.services.paseo-server;
  user = config.users.users.${cfg.user} or null;
  home = if user != null then user.home else "";
  paseoHome = "${home}/.paseo";

  # 系统 profile 路径跨 generation 稳定；config.json 里不能写 store 路径，否则 GC 后悬空。
  ompDirenvCommand = "/run/current-system/sw/bin/omp-direnv";

  # Paseo 以 agent cwd 启动 omp；包一层让 omp 在 direnv/devenv 环境里运行。
  ompDirenv = pkgs.writeShellScriptBin "omp-direnv" ''
    # stdout 是 omp 的 RPC 通道，exec 前不得输出。
    # 阻塞到 direnv/devenv 加载完成；等待上限由 Paseo 的 rpcTimeoutMs 决定，这里不再另设超时。
    eval "$(direnv export bash)" || true
    exec omp "$@"
  '';

  # config.json 的出厂默认值，只补全缺失键，已有值（含用户手动修改）始终优先。
  # rpcTimeoutMs 同时是 Paseo 等 omp 就绪的上限（默认 20s）和 omp RPC 请求超时（默认 60s）；
  # omp-direnv 会阻塞到 direnv 加载完，故放宽到 5 分钟。代价：RPC 卡死时最长 5 分钟才报错。
  defaultSettings = (pkgs.formats.json { }).generate "paseo-default-settings.json" {
    version = 1;
    daemon = {
      # 预先创建文件会跳过上游的新配置默认值；显式关闭 relay，避免落入旧配置的开启语义。
      relay.enabled = false;
      tools = {
        enabled = false;
        groups = {
          orchestration = false;
          schedules = false;
          changeRequests = false;
          browser = false;
        };
      };
      terminalProfiles = [
        {
          id = "pi";
          name = "OMP";
          command = "omp";
          args = [ "{{{prompt}}}" ];
          icon = "pi";
        }
      ];
    };
    agents = {
      providers = {
        omp = {
          command = [ ompDirenvCommand ];
          options.rpcTimeoutMs = 300000;
          enabled = true;
        };
        antigravity.enabled = false;
        muse.enabled = false;
        pi.enabled = false;
        opencode.enabled = false;
        copilot.enabled = false;
        codex.enabled = false;
        claude.enabled = false;
      };
    }
    // lib.optionalAttrs (cfg.metadataGenerationProviders != [ ]) {
      metadataGeneration.providers = cfg.metadataGenerationProviders;
    };
  };

  # 每次启动前把默认值并入 config.json。不用符号链接，因为 Paseo 与用户都会改写该文件。
  # 以用户文件为底递归补缺，保持其键序；数组与标量不做拼接，存在即以用户值为准。
  seedConfig = pkgs.writeShellApplication {
    name = "paseo-seed-config";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      config="$PASEO_HOME/config.json"
      umask 077
      mkdir -p "$PASEO_HOME"
      tmp=$(mktemp "$PASEO_HOME/.config.json.XXXXXX")
      trap 'rm -f "$tmp"' EXIT

      if [ -e "$config" ]; then
        jq -s '
          def fill($d):
            if type == "object" and ($d | type) == "object" then
              reduce ($d | keys_unsorted[]) as $k (.;
                .[$k] = (if has($k) then (.[$k] | fill($d[$k])) else $d[$k] end))
            else . end;
          . as [$d, $u] | $u | fill($d)
        ' ${defaultSettings} "$config" > "$tmp"
        # 已含全部默认键时不改写文件，避免无谓的重排与 mtime 变化。
        if jq -e -n --slurpfile cur "$config" --slurpfile new "$tmp" '$cur == $new' > /dev/null; then
          exit 0
        fi
      else
        jq . ${defaultSettings} > "$tmp"
      fi
      mv -f "$tmp" "$config"
    '';
  };
in
{
  options.services.paseo-server = {
    enable = lib.mkEnableOption "Paseo 常驻服务";

    package = lib.mkOption {
      type = lib.types.package;
      # inputs 是公共子模块的 specialArgs；与其 OMP 同源，父 flake 不重复声明 llm-agents。
      default = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.paseo;
      defaultText = lib.literalExpression "inputs.llm-agents.packages.\${pkgs.stdenv.hostPlatform.system}.paseo";
      description = "提供 bin/paseo-server 与 bin/paseo 的 Paseo 包。";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = config.platform.user.name;
      defaultText = lib.literalExpression "config.platform.user.name";
      description = "运行 Paseo 的已声明非 root 用户，复用其 home 和 `~/.paseo`。";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 6767;
      description = "Paseo 服务监听端口；模块不开放防火墙。";
    };

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = ''
        Paseo 监听地址。默认仅回环；改为非回环地址后，可达性由主机网络策略决定，
        且未配置认证时任何能连上的客户端都能操作 daemon。
      '';
    };

    hostnames = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ ".example.com" ];
      description = ''
        daemon 接受的额外 Host 头（防 DNS rebinding）。localhost 与字面 IP 始终允许；
        通过域名访问时必须列出，前导点匹配该域及其子域。
      '';
    };

    metadataGenerationProviders = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf lib.types.str);
      default = [ ];
      example = [
        {
          provider = "omp";
          model = "fast";
        }
      ];
      description = "写入 `~/.paseo/config.json` 默认值的 `agents.metadataGeneration.providers` 列表；为空时不写入默认覆盖。";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        systemd `EnvironmentFile`，用于注入不进入 Nix store 的 daemon 认证口令等机密。
        应指向运行时渲染的受限文件（例如 sops template）。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package
      ompDirenv
    ];

    assertions = [
      {
        assertion = cfg.user != "root" && user != null && user.uid != 0 && home != "" && home != "/";
        message = "services.paseo-server.user 必须是已声明、有独立 home 的非 root 用户。";
      }
    ];

    systemd.services.paseo-server = {
      description = "Paseo server";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      # Paseo 承载终端与 AI agent 会话，switch 时若重启会杀死同一 cgroup 内正在执行部署的进程。
      # 因此默认跳过 switch 自动重启；升级 Paseo 或调整单元配置后需手动 `systemctl restart paseo-server` 或重启生效。
      restartIfChanged = lib.mkDefault false;
      unitConfig.RequiresMountsFor = [ home ];
      startLimitIntervalSec = 60;
      startLimitBurst = 5;
      # 系统单元不读取交互 shell；仅加入静态路径，不复制登录环境或机密。
      path = [
        cfg.package
        pkgs.git
        pkgs.openssh
        "${home}/.nix-profile"
        "/etc/profiles/per-user/${cfg.user}"
        "/run/wrappers"
        "/run/current-system/sw"
        "${home}/.local"
      ];

      environment = {
        HOME = home;
        PASEO_HOME = paseoHome;
        PASEO_LISTEN = "${cfg.listenAddress}:${toString cfg.port}";
      }
      // lib.optionalAttrs (cfg.hostnames != [ ]) {
        PASEO_HOSTNAMES = lib.concatStringsSep "," cfg.hostnames;
      };

      serviceConfig = {
        User = cfg.user;
        WorkingDirectory = home;
        ExecStartPre = "${seedConfig}/bin/paseo-seed-config";
        # bin/paseo-server 是 supervisor 入口，负责 worker 崩溃重启与终端清理。
        ExecStart = "${cfg.package}/bin/paseo-server";
        # worker 收到 SIGTERM 后最多 10 秒强制退出，留出余量避免被 SIGKILL。
        TimeoutStopSec = 15;
        Restart = "on-failure";
        RestartSec = 5;
      }
      // lib.optionalAttrs (cfg.environmentFile != null) {
        EnvironmentFile = [ cfg.environmentFile ];
      };
    };

    # 不自动开放防火墙，也不改变 Paseo 的认证或沙箱行为。
  };
}
