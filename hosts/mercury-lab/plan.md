# mercury-lab 重装与基础配置计划

目标：用 disko + nixos-anywhere 重装 `10.10.10.85`（重装后固定为 `10.10.10.2`）上的 NixOS，把 root 与数据分区分离，并把最小基础配置纳入本仓库，后续通过 `nh --target-host` 部署。

## 现状与约束（阶段 1 已采集）

- 目标机：当前地址 `10.10.10.85`（主机名当前为 `nixos`），位于 desktop 的 `10.10.10.0/24` NAT 网络后面，desktop 是 `10.10.10.1`。
- 当前网络：`eno1` DHCP 获得 `10.10.10.85/24`，网关 `10.10.10.1`，DNS `223.5.5.5`；`wlp1s0` 未启用。
- 硬件：UEFI，`x86_64`，31Gi 内存，单盘 `nvme0n1`（476.9G）。
- 当前分区：`nvme0n1p1` 1G vfat `/boot`；`nvme0n1p2` 467.1G btrfs `/`，含 `home`、`nix`、`srv`、`tmp` 等子卷（`/home`、`/nix` 各自挂载子卷）；`nvme0n1p3` 8.8G swap。
- 当前系统：NixOS 26.11，`system.stateVersion = "26.11"`，sshd 监听 22，root 仅密钥登录。
- 当前数据很少：`/home/qwerhyy` 28K、`/root` 56K、`/var/lib` 352K，总占用约 2.2G，基本是全新安装，没有需要保留的大数据。
- **nixos-anywhere + disko 的默认行为会重新分区并格式化目标盘**。当前盘上数据很少，确认无需保留后可直接重装。

## 方案选择

采用 **disko 声明分区 + nixos-anywhere 首次安装**，日常更新继续用 `nh os switch --target-host`。不引入 deploy-rs：单台远程机用不上多节点/自动回滚，且目标机仍可通过 desktop 的局域网访问。

### 磁盘布局（已确认）

单盘 UEFI，设备 `/dev/nvme0n1`：

| 分区 | 大小 | 文件系统 | 挂载点 |
| --- | --- | --- | --- |
| ESP | 1G | vfat | `/boot` |
| root | 80G | btrfs（子卷 `@`） | `/` |
| swap | 8G | swap | - |
| data | 剩余全部（约 388G） | btrfs（子卷 `@home`、`@data`） | `/home`、`/data` |

- root/data 均为 btrfs，挂载选项含 `compress=zstd`、`noatime`；root 使用 `@` 子卷便于后续快照。
- `@home` 和 `@data` 位于独立 data 分区，重装 root 不会影响用户数据和 `/data`。
- 不建议把整个 `/var/lib` 挂到数据盘，NixOS 激活依赖其中许多目录。需要保留特定服务状态时，再按目录单独挂载。
- 如果目标是“root 可随时清空重装且服务状态不丢”，再考虑 impermanence + `/persist`，本阶段先不引入。

### 网络与用户（已确认）

- 网络固定为 `10.10.10.2/24`，网关 `10.10.10.1`，DNS `223.5.5.5`，网卡 `eno1`，使用 systemd-networkd。
- desktop 的 DHCP 地址池 `PoolOffset` 已从 2 改为 3，避开静态地址 `10.10.10.2`。
- `qwerhyy` 加入 `wheel`，启用 `security.sudo.wheelNeedsPassword = true`。仓库不保存密码 hash，重装后需通过 root SSH 执行 `passwd qwerhyy` 设置密码，否则无法使用 sudo。

## 文件变更清单（阶段 2 已实施）

1. `flake.nix`
   - 增加 `disko` input（follows `nixpkgs`）并更新 `flake.lock`。
   - 增加 `nixosConfigurations.mercury-lab`（通过 `mkHost`）；`hosts/mercury-lab/default.nix` 导入 `disko.nixosModules.disko` 与 `./disko.nix`。
2. `hosts/mercury-lab/disko.nix`
   - 定义上述 ESP/root/swap/data 分区与 btrfs 子卷布局。
3. `hosts/mercury-lab/default.nix`
   - 导入 `./hardware-configuration.nix`、`./disko.nix` 与 `modules/profiles/lab-server.nix`（内含 `modules/common/{nix,substituters,boot}.nix`）。
   - 静态网络 systemd-networkd 配置；hostname `mercury-lab`；时区 `Asia/Shanghai`；locale 与 desktop 一致。
   - OpenSSH 仅密钥登录，root 与 `qwerhyy` 共用 desktop 的公钥；`qwerhyy` 属于 `wheel`，sudo 需要密码。
   - `system.stateVersion = "26.11"`。
4. `hosts/mercury-lab/hardware-configuration.nix`
   - 已通过目标机 `nixos-generate-config --show-hardware-config --no-filesystems` 生成。
5. `modules/common/nix.nix`
   - 通用 nix 设置与 shells；desktop 的 NetworkManager 行为放在 `modules/profiles/workstation.nix`。
6. `hosts/desktop/default.nix`
   - DHCP `PoolOffset` 从 2 改为 3，避免和 `10.10.10.2` 冲突。
7. `justfile`
   - 增加 `rebuild-remote host target`，默认 `host=mercury-lab`、`target=root@10.10.10.2`。
8. sops（后续阶段）
   - mercury-lab 复用 desktop 的 `/var/lib/sops-nix/key.txt` 和 `secrets/desktop.yaml`，密钥需手动复制，并在 `secrets/mercury-lab.nix` 里按需列出 secrets。
   - 重装会清空 `/var/lib/sops-nix`，需保留一份离线备份。

## 实施步骤

### 阶段 1：信息采集与备份

- [x] 确认目标机可 root SSH 登录，并采集基本信息（磁盘、网络、UEFI、架构、内存、sshd、stateVersion），结果见“现状与约束”。
- [x] 确认架构为 `x86_64`，sshd 端口为 22；内存 31Gi，无需 `--no-disko-deps`。
- [x] 记录当前网络配置与 `system.stateVersion = "26.11"`。
- [x] 已确认无需保留现有数据，直接重装。

### 阶段 2：仓库配置

- [x] 添加 disko input 和 `nixosConfigurations.mercury-lab`。
- [x] 编写 `disko.nix` 与 `default.nix`。
- [x] 生成 `hardware-configuration.nix`。
- [x] 本地评估与构建，确认 root 的 SSH 公钥进了配置、`diskoScript` 可构建。
- [x] 尝试 VM 测试：disko 的 installTest 默认只有 4GB 测试盘，放不下 80G root 分区，故未通过（属于测试环境限制，不是配置错误）。


### 阶段 3：首次安装

- [x] 执行安装（目标机原地址 `10.10.10.85`）：

  ```sh
  NA=/nix/store/dh59qlgk1zhn6z103xahwkli2dgc5ib4-nixos-anywhere-1.14.0
  "$NA/bin/nixos-anywhere" --flake .#mercury-lab \
    --target-host root@10.10.10.85 --copy-host-keys
  ```

  首次 kexec 后安装环境通过 DHCP 获得 `10.10.10.9`，原命令等 `.85` 重连超时；随后从安装环境继续：

  ```sh
  "$NA/bin/nixos-anywhere" --flake .#mercury-lab \
    --target-host root@10.10.10.9 --phases disko,install,reboot --copy-host-keys
  ```

- [x] 阶段顺序为 `kexec → disko → install → reboot`。disko 阶段之前原磁盘不受影响；进入 disko 后磁盘会被重新格式化。
- [x] 首次启动后验证：`10.10.10.2` 可 root SSH 登录，`mercury-lab` 主机名正确，`/`、`/home`、`/data`、`/boot` 挂载与子卷正确，systemd-networkd 和 sshd 正常，SSH host key 沿用原密钥。
- [ ] 通过 root SSH 执行 `passwd qwerhyy` 设置密码，再验证 sudo 需要密码且工作正常。当前 `qwerhyy` 密码状态为 L（锁定）。
- [ ] 在 desktop 上应用配置（`just rebuild`），使 DHCP 池改动生效。

### 阶段 4：后续部署与密钥

- [ ] 日常更新（安装后新地址为 `10.10.10.2`）：

  ```sh
  nh os switch .#mercury-lab --target-host root@10.10.10.2
  # 或
  just rebuild-remote
  ```

- [ ] 如需 sops：把 desktop 的 `/var/lib/sops-nix/key.txt` 复制到 mercury-lab，并在 `secrets/mercury-lab.nix` 中添加所需 secret；保留离线备份。
- [ ] 如需恢复备份数据：挂载/复制到 `/data` 或用户目录，并修正属主与权限。

## 回滚与风险

- 安装前未备份时，disko 阶段会不可逆地清空待格式化磁盘。
- 远程重装最大的风险是重启后网络或 SSH 不可用：
  - root 与 `qwerhyy` 的 authorizedKeys 已写入配置，sshd 仅密钥登录；
  - 重装后 IP 由 `10.10.10.85` 变为 `10.10.10.2`，需用新地址连接；
  - `--copy-host-keys` 复用原主机密钥；如果旧 IP 的 known_hosts 条目干扰，执行 `ssh-keygen -R 10.10.10.85` 并检查 `10.10.10.2`。
- 若 disko 之前失败，可重启回到旧系统；进入 disko 之后只能重装或现场恢复。
- `nh` 远程激活没有自动回滚；修改 SSH/防火墙/网络配置时先准备现场或带外访问。
- `boot.nix` 使用 `linuxPackages_latest`；`hardware-configuration.nix` 已包含 `nvme` 等 initrd 模块。若安装后无法启动，需要检查内核或现场恢复。
- `qwerhyy` 重装后初始没有密码；在设置前只能通过 root SSH 管理。

## 待确认的决策

1. 是否立即接入 sops；若接入，主机 age key 的存放位置。

## 验收标准

- [x] `nixosConfigurations.mercury-lab` 能正常评估和构建；VM 测试因 disko 4GB 测试盘限制未通过，已实际安装验证。
- [x] 安装后目标机能通过 `10.10.10.2` 的 SSH 密钥登录，重启后网络可达。
- [x] `/`、`/home`、`/data` 挂载正确，root 与 data 为独立分区，重装 root 不影响 home 和 `/data`。
- [x] 基础配置（hostname、用户、sudo、sshd、时区、nix 设置/substituters）已纳入仓库。
- [ ] `just rebuild-remote` 可正常更新。
- [ ] 已通过 root SSH 设置 `qwerhyy` 密码并验证 sudo 需要密码。
