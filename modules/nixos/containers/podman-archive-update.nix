{ pkgs, name, stateDir, bluePort, greenPort }:
let
  image = "localhost/${name}";
in
pkgs.writeShellApplication {
  name = "${name}-update";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.curl
    pkgs.gzip
    pkgs.iproute2
    pkgs.nginx
    pkgs.podman
    pkgs.systemd
    pkgs.util-linux
  ];
  text = ''
    set +x
    if [[ "$(id -u)" != 0 ]]; then
      echo "${name}-update must run as root" >&2
      exit 1
    fi
    install -d -o root -g nginx -m 0750 ${stateDir}
    exec 9>${stateDir}/update.lock
    flock -n 9 || {
      echo "${name} update is already running" >&2
      exit 75
    }

    IFS= read -r image_id
    IFS= read -r source_sha
    if [[ ! "$image_id" =~ ^sha256:[0-9a-f]{64}$ ]] ||
       [[ ! "$source_sha" =~ ^[0-9a-f]{40}$ ]]; then
      echo "invalid image ID or source commit" >&2
      exit 2
    fi

    current="$(cat ${stateDir}/current-slot)"
    case "$current" in
      blue) target=green; target_port=${toString greenPort}; old_port=${toString bluePort} ;;
      green|none) target=blue; target_port=${toString bluePort}; old_port=${toString greenPort} ;;
      *) echo "invalid current slot: $current" >&2; exit 2 ;;
    esac
    target_unit="${name}-$target.service"
    target_image="${image}:$target"
    # 上一轮排空超时的槽位可能还在服务连接，不可直接重启它。
    connections="$(ss -Htan state established "sport = :$target_port")"
    if [[ -n "$connections" ]]; then
      echo "$target_unit still has active connections; refusing to replace it" >&2
      exit 75
    fi

    archive_dir="$(mktemp -d ${stateDir}/incoming.XXXXXX)"
    trap 'rm -rf -- "$archive_dir"' EXIT
    gzip -dc > "$archive_dir/image.tar"
    podman load --input "$archive_dir/image.tar"
    incoming_image="${image}:git-$source_sha"
    loaded_id="$(podman image inspect --format '{{.Id}}' "$incoming_image")"
    revision="$(podman image inspect --format '{{index .Labels "org.opencontainers.image.revision"}}' "$incoming_image")"
    if [[ "sha256:$loaded_id" != "$image_id" || "$revision" != "$source_sha" ]]; then
      echo "loaded image does not match deployment revision" >&2
      exit 2
    fi

    podman tag "$image_id" "$target_image"
    # Notify=healthy 保证备用容器健康后才尝试切流；当前槽位保持运行。
    if ! systemctl restart "$target_unit"; then
      systemctl stop "$target_unit"
      exit 1
    fi
    if ! response="$(curl --noproxy '*' --fail --silent --show-error --max-time 10 \
      "http://127.0.0.1:$target_port/healthz")" || [[ "$response" != '{"status":"ok"}' ]]; then
      echo "${name} standby health check failed" >&2
      systemctl stop "$target_unit"
      exit 1
    fi

    upstream=${stateDir}/active-upstream.conf
    old_upstream="$(cat "$upstream")"
    replace_upstream() {
      printf '%s\n' "$1" > "$upstream.tmp"
      chown root:nginx "$upstream.tmp"
      chmod 0640 "$upstream.tmp"
      mv "$upstream.tmp" "$upstream"
    }
    replace_upstream "server 127.0.0.1:$target_port;"
    if ! nginx -t; then
      replace_upstream "$old_upstream"
      systemctl stop "$target_unit"
      exit 1
    fi
    if ! systemctl reload nginx; then
      replace_upstream "$old_upstream"
      # 恢复失败时保留两个槽位，避免停止仍可能被 Nginx 引用的后端。
      if ! systemctl reload nginx; then
        echo "${name} upstream rollback failed; both slots retained for recovery" >&2
        exit 1
      fi
      systemctl stop "$target_unit"
      exit 1
    fi

    printf '%s\n' "$target" > ${stateDir}/current-slot.tmp
    mv ${stateDir}/current-slot.tmp ${stateDir}/current-slot
    printf '%s\n' "$image_id" > ${stateDir}/current-digest.tmp
    mv ${stateDir}/current-digest.tmp ${stateDir}/current-digest
    printf '%s\n' "$source_sha" > ${stateDir}/current-source-sha.tmp
    mv ${stateDir}/current-source-sha.tmp ${stateDir}/current-source-sha

    if [[ "$current" != none ]]; then
      drained=false
      for _ in $(seq 1 60); do
        connections="$(ss -Htan state established "sport = :$old_port")"
        if [[ -z "$connections" ]]; then
          drained=true
          break
        fi
        sleep 1
      done
      if [[ "$drained" == true ]]; then
        systemctl stop "${name}-$current.service"
      else
        echo "${name}-$current still has active connections; leaving it running" >&2
      fi
    fi
    echo "${name} is now serving $image_id ($source_sha) on $target"
  '';
}
