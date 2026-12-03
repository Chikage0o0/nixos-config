{ image, buildPkgs }:
let
  inherit (image.pkgs) lib;
  c = image.config;
  sdImageModule = image.pkgs.path + "/nixos/modules/installer/sd-card/sd-image.nix";
  extlinuxBuilder =
    image.pkgs.path
    + "/nixos/modules/system/boot/loader/generic-extlinux-compatible/extlinux-conf-builder.nix";
  targetExtlinux = import extlinuxBuilder {
    inherit lib;
    pkgs = image.pkgs.buildPackages;
  };
  nativeExtlinux = import extlinuxBuilder {
    inherit lib;
    pkgs = buildPkgs;
  };
  targetXz = "${image.pkgs.buildPackages.xz}/bin/xz";
  nativeXz = "${buildPkgs.xz}/bin/xz";
  nativeImage = image.extendModules {
    modules = [
      (
        args:
        let
          nativeModule = import sdImageModule (args // { pkgs = buildPkgs; });
        in
        {
          # 只取构建派生，不能替换整个模块：首次启动扩容服务必须保留 ARM 工具。
          system.build.sdImage = lib.mkForce nativeModule.config.system.build.sdImage;
          sdImage = {
            rootFilesystemImage = lib.mkForce nativeModule.options.sdImage.rootFilesystemImage.default;
            # 公共板卡 hook 显式引用构建工具，也需要切换为原生程序。
            populateRootCommands = lib.mkForce (
              lib.replaceStrings [ "${targetExtlinux}" ] [ "${nativeExtlinux}" ] c.sdImage.populateRootCommands
            );
            postBuildCommands = lib.mkForce (
              lib.replaceStrings [ targetXz ] [ nativeXz ] c.sdImage.postBuildCommands
            );
          };
        }
      )
    ];
  };
in
# 上游 hook 变化时明确失败，避免升级后悄悄重新依赖 ARM 仿真。
assert lib.assertMsg
  (lib.hasInfix (builtins.unsafeDiscardStringContext "${targetExtlinux}") c.sdImage.populateRootCommands)
  "Orange Pi image no longer uses the expected Extlinux population hook";
assert lib.assertMsg
  (lib.hasInfix (builtins.unsafeDiscardStringContext targetXz) c.sdImage.postBuildCommands)
  "Orange Pi image no longer uses the expected XZ compression hook";
assert buildPkgs.stdenv.buildPlatform.system == buildPkgs.stdenv.hostPlatform.system;
assert lib.assertMsg (
  nativeImage.config.system.build.toplevel.drvPath == c.system.build.toplevel.drvPath
) "Native image packaging must not change the target system";
nativeImage.config.system.build.sdImage.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    rootFilesystemImage = nativeImage.config.sdImage.rootFilesystemImage;
    targetSystem = c.system.build.toplevel;
  };
})
