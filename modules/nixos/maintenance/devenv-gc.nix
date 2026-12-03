# 定时执行 `devenv gc`：清理 ~/.local/share/devenv/gc 的失效历史链接，并回收其指向的已失效 shell。
# devenv 在每台主机都随系统安装；没有 devenv 历史的主机由 ConditionDirectoryNotEmpty 跳过。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.devenvGc;
  user = config.platform.user.name;
  home = config.users.users.${user}.home;

  # `devenv gc` 本身与项目无关，但在没有 devenv.lock 的目录里会先联网锁定 devenv/nixpkgs 输入，
  # 定时任务因此依赖 GitHub 可达。已有锁的项目目录可离线运行，所以借用其中之一。
  script = pkgs.writeShellApplication {
    name = "devenv-gc";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.devenv
      pkgs.findutils
    ];
    text = ''
      found=0
      while IFS= read -r dir; do
        found=1
        if (cd "$dir" && devenv --no-tui gc </dev/null); then
          exit 0
        fi
        echo "devenv gc failed in $dir; trying the next project" >&2
      done < <(
        find "$HOME" -maxdepth 4 \( -name node_modules -o -name .git \) -prune \
          -o -name devenv.lock -printf '%T@ %h\n' | sort -rn | cut -d' ' -f2-
      )
      if [ "$found" = 0 ]; then
        echo "no project with devenv.lock under $HOME; nothing to do" >&2
        exit 0
      fi
      exit 1
    '';
  };
in
{
  options.services.devenvGc = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "是否定时以主用户身份执行 `devenv gc`。";
    };

    dates = lib.mkOption {
      type = lib.types.str;
      default = "Mon *-*-* 03:00:00";
      description = "systemd OnCalendar 表达式；默认晚于 nix-gc 的每周一 00:00，避免与全库回收抢锁。";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.devenv-gc = {
      description = "Garbage-collect devenv environments of ${user}";
      unitConfig.ConditionDirectoryNotEmpty = "${home}/.local/share/devenv/gc";
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStart = lib.getExe script;
        # 历史链接较多时单次回收可能耗时数十分钟。
        TimeoutStartSec = "2h";
        Nice = 10;
        IOSchedulingClass = "idle";
      };
    };

    systemd.timers.devenv-gc = {
      description = "Weekly devenv garbage collection";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.dates;
        Persistent = true;
      };
    };
  };
}
