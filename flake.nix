# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# 小欧输入法（OPI）Nix 入口：fcitx5 插件 + 桌面设置/状态栏应用（界面与功能对齐
# Linux 的 deb/rpm 包）。全部从源码构建，构建过程不联网（Gradle 依赖预先按哈希固定）。
#
# 用法：
#   packages.x86_64-linux.opi         —— fcitx5 addon + 桌面应用 + opi-ctl（全部组件）
#   overlays.default                  —— pkgs.opi（按使用方的 nixpkgs 构建，fcitx5 ABI 同源）
#   nixosModules.default              —— programs.opi.enable = true;
{
  description = "小欧输入法（OPI）— fcitx5 Chinese input method with desktop settings and status bar";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      systems = [ "x86_64-linux" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      opiFor = pkgs: pkgs.callPackage ./nix/package.nix { };
    in
    {
      packages = forAllSystems (pkgs: rec {
        opi = opiFor pkgs;
        default = opi;
      });

      overlays.default = final: _prev: {
        opi = opiFor final;
      };

      nixosModules.default = import ./nix/module.nix { inherit opiFor; };

      checks = forAllSystems (
        pkgs:
        let
          opi = self.packages.${pkgs.stdenv.hostPlatform.system}.opi;
        in
        {
          inherit opi;
          smoke = pkgs.runCommand "opi-smoke" { } ''
            test -f ${opi}/lib/fcitx5/libfcitx5_opi_glue.so
            test -f ${opi}/lib/fcitx5/libfcitx5_opi.so
            test -f ${opi}/share/fcitx5/addon/opi_fcitx5.conf
            test -f ${opi}/share/fcitx5/inputmethod/opi.conf
            test -s ${opi}/share/opi/luna.opid
            test -s ${opi}/share/opi/trad.opid
            test -s ${opi}/share/opi/symbol_categories.tsv
            test -s ${opi}/share/opi/wubi86.opid
            test -x ${opi}/bin/opi
            test -x ${opi}/bin/opi-ctl
            test -f ${opi}/lib/opi/opi.jar
            test -f ${opi}/lib/opi/libopi_ffi.so
            test -f ${opi}/share/applications/opi-settings.desktop
            test -f ${opi}/etc/xdg/autostart/opi-statusbar.desktop
            touch $out
          '';
        }
      );
    };
}
