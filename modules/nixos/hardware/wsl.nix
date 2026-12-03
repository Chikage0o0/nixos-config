{ config, lib, pkgs, ... }:
let
  cfg = config.platform;
in
{
  config = lib.mkIf cfg.machine.wsl.enable {
    wsl = {
      enable = true;
      defaultUser = cfg.user.name;
      interop.register = true;
    };

    # usbipd-win 透传的串口设备属于 dialout 组
    users.users.${cfg.user.name}.extraGroups = [ "dialout" ];

    system.activationScripts.fixWslgRuntimeMounts = {
      deps = [ "users" ];
      text = ''
        fix_wslg_runtime_mounts() {
          local wsl_user=${lib.escapeShellArg cfg.user.name}
          local runtime_uid runtime_dir mount_count top_options src dst

          runtime_uid="$(${pkgs.coreutils}/bin/id -u "$wsl_user" 2>/dev/null || true)"
          if [ -z "$runtime_uid" ]; then
            return 0
          fi

          runtime_dir="/run/user/$runtime_uid"
          if [ ! -d "$runtime_dir" ]; then
            return 0
          fi

          set -- $(${pkgs.util-linux}/bin/findmnt --mountpoint "$runtime_dir" --noheadings --output TARGET 2>/dev/null)
          mount_count="$#"
          while [ "$mount_count" -gt 1 ]; do
            top_options="$(${pkgs.util-linux}/bin/findmnt --mountpoint "$runtime_dir" --noheadings --output OPTIONS 2>/dev/null | ${pkgs.coreutils}/bin/tail -n 1)"

            case ",$top_options," in
              *,uid=$runtime_uid,*)
                case ",$top_options," in
                  *,mode=700,*)
                    break
                    ;;
                esac
                ;;
            esac

            echo "detaching WSLg runtime overlay from $runtime_dir"
            if ! ${pkgs.util-linux}/bin/umount "$runtime_dir"; then
              ${pkgs.util-linux}/bin/umount --lazy "$runtime_dir"
            fi

            set -- $(${pkgs.util-linux}/bin/findmnt --mountpoint "$runtime_dir" --noheadings --output TARGET 2>/dev/null)
            mount_count="$#"
          done

          if [ ! -d /mnt/wslg/runtime-dir ]; then
            return 0
          fi

          for src in /mnt/wslg/runtime-dir/wayland-0 /mnt/wslg/runtime-dir/wayland-0.lock /mnt/wslg/runtime-dir/pulse; do
            if [ ! -e "$src" ]; then
              continue
            fi

            dst="$runtime_dir/$(${pkgs.coreutils}/bin/basename "$src")"
            if [ -L "$dst" ] && [ ! -e "$dst" ]; then
              ${pkgs.coreutils}/bin/rm -f "$dst"
            fi

            if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
              ${pkgs.coreutils}/bin/ln -s "$src" "$dst"
            fi
          done
        }

        fix_wslg_runtime_mounts
      '';
    };
  };
}
