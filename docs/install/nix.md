<!-- SPDX-FileCopyrightText: 2026-2027 erik.xyz -->
<!-- SPDX-License-Identifier: MIT -->

# Nix / NixOS 安装与构建

Nix 包从源码构建与 deb/rpm 同一套 Linux 产物：fcitx5 插件（Rust `fcitx5_opi` + C++ 胶水）、
桌面应用（Compose Desktop：设置窗 / 状态栏 / 符号页 / 虚拟键盘 / 剪贴板 / 语音）、
`opi-ctl` 与词库/符号数据；界面与功能对齐 Linux 的 deb/rpm 包，不使用预编译二进制重打包。
站点下载区还提供 x86_64-linux 的**预构建离线二进制缓存包**（见 §3），适合无网构建环境。

> **验证边界**：在受限 rootless Nix 2.31 环境里实测 `nix flake check`、`nix build .#opi`、
> smoke 检查、桌面启动器与 TLS 请求、NixOS 模块 eval 均通过；站点离线包的解压、
> `install.sh`（store 已有闭包时导入 0 路径、`nix profile add` 成功）也已实测；**未在真实
> NixOS 图形会话里端到端验证**（fcitx5 注入、状态栏自启、语音引擎下载后的 `.so` 加载与真机麦克风同
> [`linux.md`](linux.md) §8 的未验证项），空 store 冷导入未实测。`flake.lock` 已入库，
> `nix flake check` 在 CI 的 `nix` job 中运行。

## 1. NixOS（推荐：模块）

在 `flake.nix` 中加入输入，并启用模块：

```nix
{
  inputs.opi.url = "github:erikwang2013/opi";

  outputs = { self, nixpkgs, opi, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        opi.nixosModules.default
        {
          programs.opi.enable = true;
          # 可选：使用自己的 nixpkgs 构建（默认用模块所在 flake 的 nixpkgs）
          # programs.opi.package = opi.overlays.default;
        }
      ];
    };
  };
}
```

模块会：

- 把 `pkgs.opi` 加进 `i18n.inputMethod.fcitx5.addons`，并把 `i18n.inputMethod.type`
  默认设为 `fcitx5`（若别的模块显式设成 ibus 等，会给出 warning；模块只提供 fcitx5 插件）；
- 把包加入 `environment.systemPackages`，让菜单入口 `opi-settings.desktop`、
  状态栏自启项 `opi-statusbar.desktop` 与 `opi-ctl` 进入系统 profile。

启用后重启或重新登录，在 fcitx5 输入法组里添加「小欧输入法」（与 deb/rpm 相同，见
[`linux.md`](linux.md) §4）。

## 2. 非 NixOS（overlay / 直接安装）

```bash
# 构建并运行桌面设置窗（需要图形会话）
nix run github:erikwang2013/opi

# 安装到用户 profile：提供 opi、opi-ctl 与 share/opi 数据
nix profile install github:erikwang2013/opi

# 本地仓库构建与检查
nix build .#opi
nix flake check -L --no-write-lock-file
```

在非 NixOS 系统上把 fcitx5 插件交给 fcitx5 加载时，用 overlay 包与 fcitx5 同源构建：

```nix
# configuration.nix / home-manager / devShell 中
nixpkgs.overlays = [ opi.overlays.default ];
# fcitx5 需要按 fcitx5-with-addons 的方式加载 pkgs.opi：
#   fcitx5-with-addons.override { addons = [ pkgs.opi ]; }
# 或把 pkgs.opi/lib/fcitx5 加进 FCITX_ADDON_DIRS，并保证 share/fcitx5 在 XDG_DATA_DIRS。
```

`overlays.default` 提供 `pkgs.opi`，用使用方的 nixpkgs 构建，避免与系统 fcitx5 ABI 不一致。

## 3. 站点离线包（预构建二进制缓存，x86_64-linux）

站点下载区「Linux · Nix / NixOS」与 GitHub Release 提供
`opi-<版本>-nix-x86_64-linux.tar.zst`：内含 `nix build .#opi` 产出的完整运行时闭包
（OPI + fcitx5 / 最小 JRE / X11 等依赖），按 Nix 二进制缓存格式打包，并附带
`store-path.txt`、`install.sh` 与说明。适合本机有 Nix 但无法联网构建的环境：

```bash
tar --zstd -xf opi-1.31.28-nix-x86_64-linux.tar.zst
cd opi-1.31.28-nix-x86_64-linux
./install.sh
```

`install.sh` 执行 `nix copy --no-check-sigs --from file://$PWD/cache <store-path>` 离线导入闭包，
再用 `nix profile add`（旧版 Nix 回退 `nix-env -i`）安装；导入后可直接运行
`<store-path>/bin/opi --settings`。NixOS 仍推荐用 §1 的模块或 flake 从系统 nixpkgs 构建
（fcitx5 ABI 同源）；离线包不依赖网络，但体积约 205 MB（包含 JRE、fcitx5 与 X11 运行时）。

## 4. 包内容与实现（维护者）

| 路径 | 说明 |
|---|---|
| `flake.nix` | 入口：`packages.x86_64-linux.opi` / `default`、`overlays.default`、`nixosModules.default`、`checks`（构建 + smoke） |
| `nix/package.nix` | 从源码构建：`cargo build`（`fcitx5_opi`、`opi_ffi`、`opi-ctl`）、CMake 构 fcitx5 胶水、Gradle 9.1.0 离线构桌面 uber jar；用 jlink 裁剪的最小 JRE 21 启动 `opi.jar`；`patchelf` 补 RPATH |
| `nix/module.nix` | NixOS 模块 `programs.opi.{enable,package}` |
| `nix/gradle-artifacts.json` | 桌面构建用到的全部 Maven 工件（jar/aar/pom/module 共 306 项）的 URL 与 SHA-256；Gradle 在 `--offline` 下只读这个本地 Maven 仓库 |
| `flake.lock` | 钉住 nixpkgs（当前 `nixos-unstable` 快照），`nix flake check` 不带 `--no-write-lock-file` 时也稳定 |

- 构建期不联网：Gradle 依赖由 `nix/gradle-artifacts.json` 的固定哈希 `fetchurl` 预取；
  `rustPlatform.importCargoLock` 按 `Cargo.lock` 固定全部 crate 版本与校验和。
- 运行期 `opi` wrapper 设置 `jpackage.app-path=$out/bin/opi`、`OPI_FFI_LIB=$out/lib/opi/libopi_ffi.so`
  与 `LD_LIBRARY_PATH`（Skiko/AWT、`libstdc++`、ALSA/Pulse、X11 等）。
- 词库与符号表安装在 `$out/share/opi/`；fcitx5 通过 `XDG_DATA_DIRS` 找到数据，
  桌面应用沿用 Linux 的 XDG 查找顺序（`$XDG_DATA_HOME/opi`、`$XDG_DATA_DIRS/opi`、`/usr/share/opi`）。
- 语音引擎/模型与 deb/rpm 一样不随包：在「设置 → 语音」按需下载到用户数据目录
  （`$XDG_DATA_HOME/opi/models`，缺省 `~/.local/share/opi/models`）。

升级桌面依赖时：更新 `desktop` 的依赖后重新生成 `nix/gradle-artifacts.json`（从一次干净
Gradle 构建的缓存导出全部工件路径与 SHA-256），再跑 `nix flake check` 与 `nix build .#opi`。
升级 nixpkgs：执行 `nix flake update` 并重跑 `nix flake check`。
