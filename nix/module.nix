# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# NixOS 模块 programs.opi：把 OPI 接进 fcitx5（i18n.inputMethod.fcitx5.addons），
# 并把桌面应用（设置窗/状态栏/符号页/虚拟键盘）放进系统 profile —— 包里的
# etc/xdg/autostart 状态栏自启项与 share/applications 菜单入口随 profile 生效。
{ opiFor }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.opi;
in
{
  options.programs.opi = {
    enable = lib.mkEnableOption "小欧输入法（OPI，fcitx5 插件 + 桌面设置/状态栏）";

    package = lib.mkOption {
      type = lib.types.package;
      default = opiFor pkgs;
      defaultText = lib.literalMD "用本系统的 nixpkgs 构建的 `opi`（与系统 fcitx5 同源）";
      description = "OPI 包：fcitx5 插件、桌面应用与 opi-ctl。";
    };
  };

  config = lib.mkIf cfg.enable {
    # 跟着 i18n.inputMethod.type 走：只支持 fcitx5。用 mkOverride 1001 让 GNOME 等模块
    # 设的 `type = mkDefault "ibus"`（优先级 1000）能覆盖它；没别的模块设时默认 fcitx5。
    i18n.inputMethod = {
      enable = lib.mkDefault true;
      type = lib.mkOverride 1001 "fcitx5";
      fcitx5.addons = [ cfg.package ];
    };

    # 桌面应用：菜单入口、状态栏 XDG 自启、opi-ctl 都靠它在系统 profile 里；
    # xdg.autostart 默认把 profile 里的 etc/xdg/autostart 链到 /etc/xdg/autostart。
    environment.systemPackages = [ cfg.package ];

    warnings = lib.optional (config.i18n.inputMethod.type != "fcitx5") ''
      programs.opi 只提供 fcitx5 插件，但 i18n.inputMethod.type 是 "${config.i18n.inputMethod.type}"，
      小欧输入法不会出现在输入法列表里；请把 i18n.inputMethod.type 设为 "fcitx5"。
    '';
  };
}
