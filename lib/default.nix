# lib/default.nix
# 导出库模块与通用构建辅助函数
{
  inputs,
  self,
}:
let
  platform = import ./platform { inherit inputs self; };
in
platform
// {
  inherit platform;

  containers = {
    archiveUpdate = import ../modules/nixos/containers/podman-archive-update.nix;
    blueGreenStart = import ../modules/nixos/containers/podman-blue-green-start.nix;
    imageCondition = import ../modules/nixos/containers/podman-image-condition.nix;
  };

  boards = {
    orangepiZero3 = {
      mkNativeImage = import ../modules/nixos/boards/orangepi-zero3/native-image.nix;
    };
  };
}
