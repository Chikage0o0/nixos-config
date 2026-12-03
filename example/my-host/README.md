# Example - 私有 NixOS 配置仓库最小模板

这是 [nixos-config](https://github.com/Chikage0o0/nixos-config) 公共模块库的配套私有仓库最小声明式模板。复制本目录作为私有仓库起点，只在私有仓库保存主机差异与 SOPS 加密 secrets。

预置三类示例主机：

| 主机 | 用途 | 重点展示 |
| --- | --- | --- |
| `wsl-dev` | NixOS-WSL 开发环境 | `wsl-base`、开发/AI/容器 role、OMP、ssh-agent secret |
| `server` | VPS / 家用服务器 | `server-base`、Cockpit 远程管理、Podman、硬件配置 |
| `workstation` | 物理桌面工作站 | KDE Plasma、开发/AI/容器、OMP、NVIDIA/CUDA |

## 目录结构

```text
.
├── flake.nix                          # 声明 nixpkgs 与 nixos-config-public follows，装配 nixosConfigurations
├── .gitignore                         # 忽略 result、nixos.wsl 与明文 age key
├── .sops.yaml                         # sops recipient 与加密规则
└── hosts/
    ├── wsl-dev/
    │   ├── default.nix                # WSL 差异配置
    │   └── secrets.yaml               # 示例明文；提交前须用 sops 加密
    ├── server/
    │   ├── default.nix
    │   ├── hardware-configuration.nix # 目标机生成的硬件配置占位
    │   └── secrets.yaml
    └── workstation/
        ├── default.nix
        ├── hardware-configuration.nix
        └── secrets.yaml
```

## 快速开始

1. **复制模板并初始化仓库**

   ```bash
   git clone https://github.com/Chikage0o0/nixos-config.git
   cp -r nixos-config/example/my-host ~/my-nixos-config
   cd ~/my-nixos-config
   git init
   ```

2. **生成 SOPS age 密钥并更新 `.sops.yaml`**

   ```bash
   nix shell nixpkgs#age nixpkgs#ssh-to-age nixpkgs#sops nixpkgs#mkpasswd
   mkdir -p ~/.config/sops/age
   age-keygen -o ~/.config/sops/age/keys.txt
   age-keygen -y ~/.config/sops/age/keys.txt
   # 服务器/工作站可从目标机 SSH host key 派生 recipient：
   ssh-keyscan <target-host> 2>/dev/null | ssh-to-age
   ```

   填好 `.sops.yaml` 后立即加密各主机 `secrets.yaml`：

   ```bash
   sops -e -i hosts/workstation/secrets.yaml
   sops -e -i hosts/server/secrets.yaml
   sops -e -i hosts/wsl-dev/secrets.yaml
   ```

3. **修改 `flake.nix` 中的 `commonUser` 与主机列表**，并为物理机/服务器生成硬件配置：

   ```bash
   sudo nixos-generate-config --show-hardware-config \
     > hosts/workstation/hardware-configuration.nix
   ```

   国内网络环境可在对应主机或共享模块中设置 `platform.mirrors.profile = "cn";`。

4. **评估与部署（使用原生 Nix / NixOS 命令）**

   ```bash
   git add --intent-to-add .
   nix flake check --no-build

   # 本机切换
   sudo nixos-rebuild switch --flake .#workstation

   # 远程部署（建议 boot，确认无误再重启）
   nixos-rebuild boot --flake .#server --target-host root@<target-host> --use-remote-sudo

   # 构建 WSL 导入包
   nix build .#nixosConfigurations.wsl-dev.config.system.build.tarballBuilder
   ```

## 注意事项

- 提交前确认所有 `hosts/*/secrets.yaml` 已使用 `sops` 加密，不要提交明文私钥或密码哈希。
- 传统 BIOS 主机在 `mkHost` 中设置 `machine.boot = { mode = "bios"; grubDevice = "/dev/disk/by-id/..."; };`。
- 若希望以子模块本地联调公共仓库，可将 `nixos-config-public.url` 改为 `"path:./nixos-config"` 并添加 `self.submodules = true;`。
