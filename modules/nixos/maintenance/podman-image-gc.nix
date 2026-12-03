# 回收 rootful Podman 的悬空镜像（无 tag 的旧版本，如 `podman pull` 更新 :latest 后被顶替的镜像）。
# 只用 `image prune` 不加 --all：有 tag 的镜像不动，其中包含无法重新拉取的本地构建/旁路导入镜像
# 和蓝绿回滚镜像，也不会像 `system prune` 那样删除已停止的容器。
# 已启用 NixOS autoPrune 的主机有更激进的策略，默认不再叠加本任务。
# rootless 存储（~/.local/share/containers）不在回收范围内。
{ config, lib, ... }:
let
  cfg = config.services.podmanImageGc;
  podman = config.virtualisation.podman;
in
{
  options.services.podmanImageGc = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = podman.enable && !podman.autoPrune.enable;
      defaultText = lib.literalExpression "config.virtualisation.podman.enable && !config.virtualisation.podman.autoPrune.enable";
      description = "是否定时回收悬空的 rootful Podman 镜像。";
    };

    dates = lib.mkOption {
      type = lib.types.str;
      default = "Mon *-*-* 04:30:00";
      description = "systemd OnCalendar 表达式；默认晚于 nix-gc 与 devenv-gc。";
    };

    olderThan = lib.mkOption {
      type = lib.types.str;
      default = "168h";
      description = "只回收创建时间早于此时长的悬空镜像，传给 `podman image prune --filter until=`。";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.podman-image-gc = {
      description = "Remove dangling Podman images";
      serviceConfig.Type = "oneshot";
      path = [ podman.package ];
      script = ''
        podman image prune --force --filter until=${cfg.olderThan}
      '';
    };

    systemd.timers.podman-image-gc = {
      description = "Weekly dangling Podman image cleanup";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.dates;
        Persistent = true;
      };
    };
  };
}
