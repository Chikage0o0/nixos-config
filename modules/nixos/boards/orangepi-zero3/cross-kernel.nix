# 本板内核（含 Rust 支持）在 x86_64 构建机上交叉编译，其余软件包仍使用 aarch64 原生二进制缓存。
#
# 原因：内核是系统里唯一需要本地编译的大件。原生 aarch64 内核在 x86_64 构建机上只能走 QEMU
# 仿真，编译需要数小时；交叉编译使用 x86_64 原生 gcc，并且官方 Hydra 已缓存交叉 gcc/binutils/glibc。
# 内核 Rust 支持要求 "x86_64 上运行、目标 aarch64" 的 rustc，该变体不在任何公共缓存里，
# 首次构建需从源码编译，之后留在构建机的 Nix store 中复用；nixpkgs 升级 rustc 后会重新编译。
#
# 前提：构建机为 x86_64-linux；aarch64 构建机上不需要导入此模块。
{ lib, pkgs, ... }:
let
  crossPkgs = import pkgs.path {
    localSystem = "x86_64-linux";
    crossSystem = "aarch64-linux";
    inherit (pkgs) config;
  };
  crossKernel = import ../../../../pkgs/boards/orangepi-zero3/linux {
    inherit (crossPkgs) fetchurl;
    linux = crossPkgs.linuxPackages_7_3.kernel;
  };
in
{
  # 公共板级模块以 mkForce（优先级 50）设置原生内核；这里用更高优先级覆盖。
  boot.kernelPackages = lib.mkOverride 40 (crossPkgs.linuxPackagesFor crossKernel);
}
