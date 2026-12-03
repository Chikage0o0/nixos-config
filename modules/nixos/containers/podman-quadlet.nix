{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.podmanQuadlet;
  containerServices = lib.mapAttrsToList (_: container: container.service) cfg.containers;
  pullAndTrack = lib.mapAttrsToList (
    _: container:
    ''
      current_image="$(podman inspect --format '{{.Image}}' ${lib.escapeShellArg container.container} 2>/dev/null || true)"

      podman pull ${lib.escapeShellArg container.image}
      new_image="$(podman image inspect --format '{{.Id}}' ${lib.escapeShellArg container.image})"

      if [ "$current_image" != "$new_image" ]; then
        services[${lib.escapeShellArg container.restartUnit}]=1
      fi
    ''
  ) cfg.containers;
in
{
  options.services.podmanQuadlet = {
    enable = lib.mkEnableOption "declarative Podman Quadlet image updates";

    proxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "HTTP(S) proxy URL used while pulling container images.";
    };

    containers = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              image = lib.mkOption {
                type = lib.types.str;
                description = "Container image reference to pull.";
              };

              container = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "Podman container name inspected after pulling the image.";
              };

              service = lib.mkOption {
                type = lib.types.str;
                default = "${name}.service";
                description = "Generated systemd service that must be active before inspecting the container image.";
              };

              restartUnit = lib.mkOption {
                type = lib.types.str;
                default = "${name}.service";
                description = "Systemd unit to restart after the image changes. Use the Pod unit for containers that share a Quadlet Pod.";
              };
            };
          }
        )
      );
      default = { };
      description = "Podman Quadlet containers whose images are managed on NixOS switch.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.containers != { }) {
    systemd.services.podman-quadlet-image-update = {
      description = "Pull and activate configured Podman Quadlet images";
      wants = [ "network-online.target" ] ++ containerServices;
      after = [ "network-online.target" ] ++ containerServices;
      wantedBy = [ "multi-user.target" ];
      restartTriggers = lib.mapAttrsToList (_: container: container.image) cfg.containers;
      environment = lib.optionalAttrs (cfg.proxy != null) {
        HTTP_PROXY = cfg.proxy;
        HTTPS_PROXY = cfg.proxy;
        ALL_PROXY = cfg.proxy;
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "15m";
      };
      path = [
        pkgs.podman
        pkgs.systemd
      ];
      script = ''
        declare -A services=()
        ${lib.concatStringsSep "\n" pullAndTrack}

        if (( ''${#services[@]} > 0 )); then
          systemctl restart "''${!services[@]}"
        fi
      '';
    };
  };
}
