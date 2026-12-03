{ pkgs, name, stateDir }:
{
  description = "Start the active ${name} blue-green slot";
  wantedBy = [ "multi-user.target" "nginx.service" ];
  before = [ "nginx.service" ];
  wants = [ "network-online.target" ];
  after = [ "network-online.target" ];
  path = [ pkgs.coreutils pkgs.systemd ];
  serviceConfig = {
    Type = "oneshot";
    RemainAfterExit = true;
  };
  script = ''
    slot="$(cat ${stateDir}/current-slot 2>/dev/null || printf none)"
    case "$slot" in
      blue|green) systemctl start "${name}-$slot.service" ;;
      none) echo "${name} has not been deployed; skipping slot startup." ;;
      *) echo "Invalid ${name} slot: $slot" >&2; exit 1 ;;
    esac
  '';
}
