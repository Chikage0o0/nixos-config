## 仓库定位

- 本仓库是开源、可复用的 NixOS / Home Manager 平台模块库，通过 `flake.nix` 导出 `lib.mkHost`、`nixosModules`、`homeModules`、`packages` 与 `overlays`。
- 只承载与具体个人身份、私有域名、私有节点和机密凭据无关的通用基础设施模块；个人主机差异、加密 secrets、私有代理拓扑与业务应用属于消费方私有仓库。
- 下游私有仓库应只通过本仓库 Flake 正式导出接口消费模块和包，避免直接相对路径穿透内部文件。

## 目录边界

- `lib/platform/`：主机装配构造器（`mkHost`、`mkHome`、`normalizeHost`）与 `profiles`/`roles` 解析器，不混入测试逻辑。
- `modules/shared/options.nix`：`platform.*` 选项的单一契约源。
- `modules/nixos/`：按职责域组织的 NixOS 平台模块：
  - `core/`（Nix 基础设置、通用断言、国内/上游镜像策略）
  - `boot/`（GRUB / Extlinux）、`users/`、`networking/`、`services/`（OpenSSH、Cockpit、Paseo）
  - `hardware/`（Intel/AMD/NVIDIA GPU、workstation 通用基线、WSL 运行时）
  - `boards/`（嵌入式开发板独立成域，如 `orangepi-zero3/` 含内核、镜像与交叉编译辅助）
  - `containers/`（Podman 与通用 Quadlet/离线归档蓝绿部署辅助）
  - `maintenance/`（Nix、devenv、Podman 悬空镜像定时回收）
  - `desktop/`、`i18n/`、`packages/`
- `modules/home/`：按职责域组织的 Home Manager 模块（`core/`、`shell/` 含内聚的 `starship.toml`、`git/`、`ssh-agent/`、`development/`、`desktop/`、`omp/`）。
- `profiles/`：纯 `platform.*` 机器形态默认值（优先级 `lib.mkOverride 1200`），不直接 `imports` 具体硬件/服务模块。
- `roles/`：纯 `platform.*` 能力角色开关（`lib.mkDefault`），可覆盖 profile 默认值。
- `pkgs/`：自定义包与板级内核/驱动包（板级包归入 `pkgs/boards/<board>/`）。
- `scripts/`：仓库自身维护脚本（如 `update-pkgs.sh`）。
- `tests/`：按主题拆分的 eval 契约测试（`tests/eval/{fixtures,boot,desktop,gpu,platform}.nix`），经 `tests/default.nix` 导出为 `checks`。
- `example/my-host/`：最小声明式私有仓库模板（不含重复运维脚本）。
- `docs/`：对外说明文档与历史归档（`docs/archive/`）。

## 设计约定与约束

- `platform.machine.overseas` 描述网络位置（影响 sysctl 调优等），`platform.mirrors.profile`（`"upstream"` / `"cn"`，默认 `"upstream"`）控制 Nix 与包管理器镜像源，两者保持解耦。
- `omp` 输入设为 `flake = false`，只复用上游 NixOS/Home Manager 配置 Interface；二进制包来自 `llm-agents`，避免引入上游多余构建依赖树。不要覆盖 `llm-agents` 的 `nixpkgs` 跟随，以保持 Numtide 二进制缓存命中。
- 消费方推荐显式声明自己的 `nixpkgs` 输入，并通过 `nixos-config-public.inputs.nixpkgs.follows = "nixpkgs"` 统一系统基线版本。
- 禁止在本仓库写入真实明文密钥、私有域名、私有服务器 IP 或单机专属业务依赖。

## 验证

- 修改模块、options、profiles、roles 或 `flake.nix` 后运行 `nix flake check`（或 `nix flake check --no-build` 快速评估检查）；新文件需先 `git add --intent-to-add` 或 `git add`。
- 新增平台开关或板级模块时，在 `tests/eval/` 补齐对应的契约检查。
