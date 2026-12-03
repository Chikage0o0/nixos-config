{ pkgs }:
pkgs.writeShellScript "podman-image-condition" ''
  ${pkgs.podman}/bin/podman image exists "$1"
  status=$?
  case "$status" in
    0) exit 0 ;;
    1)
      echo "Local image $1 is absent; waiting for image deployment."
      exit 1
      ;;
    *)
      # ExecCondition 将 1–254 视为跳过；存储或权限错误必须让单元失败。
      echo "Cannot inspect local image $1 (podman exit $status)." >&2
      exit 255
      ;;
  esac
''
