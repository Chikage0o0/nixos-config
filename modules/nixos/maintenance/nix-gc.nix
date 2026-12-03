# 所有受管主机的 Nix store 定时回收。默认每周一次、保留 14 天的 generations；
# 磁盘紧张的主机在主机模块里以普通优先级覆盖 dates/options，不需要重复 automatic。
{ lib, ... }:
{
  nix.gc = {
    automatic = lib.mkDefault true;
    dates = lib.mkDefault "weekly";
    options = lib.mkDefault "--delete-older-than 14d";
  };
}
