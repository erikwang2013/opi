#!/usr/bin/env python3
"""Render the 9:16 2026.12.30–2027.01.02 milestone promo with Pillow.

Usage:
  python3 render_milestone_2027_0102_pil.py preview
  python3 render_milestone_2027_0102_pil.py full
"""
import os
import subprocess
import sys

from PIL import Image, ImageDraw

import render_update_pil as base

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
W, H = base.W, base.H
FPS = base.FPS
DUR = 60.0
SCENES = [0.0, 4.2, 12.2, 20.2, 28.2, 36.2, 44.2, 52.2]
INK, INK2 = base.INK, base.INK2
TEAL, TEAL_D = base.TEAL, base.TEAL_D
RED = base.RED
MUTED, MUTED2 = base.MUTED, base.MUTED2
WHITE, LINE = base.WHITE, base.LINE
font, txt, overlay, card, pill = base.font, base.txt, base.overlay, base.card, base.pill
eyebrow, title, bullets = base.eyebrow, base.title, base.bullets


def make_header():
    img = Image.new("RGBA", (W, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((72, 52, 122, 102), radius=15, fill=TEAL + (255,))
    d.text((97, 76), "O", font=font(30, True), fill=WHITE, anchor="mm")
    d.text((138, 77), "小欧输入法", font=font(30, True), fill=INK, anchor="lm")
    d.text((1008, 78), "UPDATE · 12.30 — 01.02", font=font(19, True, True), fill=MUTED2, anchor="rm")
    return img


def chip(d, x, y, s, px=20, h=38, active=False):
    f = font(px, True)
    w = int(d.textlength(s, font=f)) + 26
    fill = TEAL + (255,) if active else (46, 139, 128, 24)
    outline = TEAL if active else (46, 139, 128, 70)
    d.rounded_rectangle((x, y, x + w, y + h), radius=h // 2, fill=fill, outline=outline, width=1)
    d.text((x + w / 2, y + h / 2), s, font=f, fill=WHITE if active else TEAL_D, anchor="mm")
    return w


def chips_row(items, px=23, padx=20, pady=12, gap=12):
    chips = [pill(s, px=px, padx=padx, pady=pady) for s in items]
    total = sum(c.width for c in chips) + gap * (len(chips) - 1)
    row = Image.new("RGBA", (total, max(c.height for c in chips)), (0, 0, 0, 0))
    x = 0
    for c in chips:
        overlay(row, c, (x, 0))
        x += c.width + gap
    return row


def fix_card(title_s, lines, h=240):
    img = card(459, h, radius=28)
    d = ImageDraw.Draw(img)
    d.text((24, 22), title_s, font=font(27, True), fill=TEAL_D)
    for i, line in enumerate(lines):
        d.text((24, 78 + i * 42), line, font=font(22), fill=INK2)
    return img


def build_s1():
    el = []
    eyebrow(el, None, "2026.12.30 — 2027.01.02 更新全览", 250)
    el.append((txt("四天四版，", 104, INK, bold=True), 72, 334, 0.25))
    el.append((txt("让输入更顺手。", 100, TEAL_D, bold=True), 72, 468, 0.42))
    el.append((txt("查得更全 · 装得更轻 · 连得更稳", 34, MUTED), 72, 668, 0.72))
    el.append((txt("五笔更顺 · 9 键更稳 · 数据更安心", 34, MUTED), 72, 724, 0.82))
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/idle.png")).convert("RGBA")
    pet = pet.resize((430, 430), Image.LANCZOS)
    glow = Image.new("RGBA", (720, 620), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for r in range(300, 0, -12):
        gd.ellipse((360 - r, 310 - r * .8, 360 + r, 310 + r * .8),
                   fill=(46, 139, 128, int(1.4 * (1 - r / 300))))
    hero = Image.new("RGBA", (720, 620), (0, 0, 0, 0))
    overlay(hero, glow, (0, 0))
    overlay(hero, pet, (145, 80))
    el.append((hero, 180, 800, 0.65))
    row = chips_row(("查得更全", "装得更轻", "用得更顺手", "更安心"), px=22, padx=18)
    el.append((row, (W - row.width) // 2, 1320, 1.20))
    note = txt("本地优先 · 离线可用 · 无账号 · 无广告 · 无遥测", 23, MUTED2)
    el.append((note, (W - note.width) // 2, 1420, 1.60))
    return el


def dict_visual():
    img = card(936, 372, radius=32)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((26, 22, 910, 90), radius=18, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 78), width=2)
    d.text((48, 56), "shenzhen", font=font(30, True, True), fill=TEAL_D, anchor="lm")
    d.line((254, 42, 254, 70), fill=TEAL, width=3)
    d.text((884, 58), "拼音输入", font=font(20), fill=MUTED2, anchor="rm")
    cands = [("深圳", True), ("岗厦", False), ("水围", False), ("皇岗", False)]
    x = 26
    for s, sel in cands:
        w = int(d.textlength(s, font=font(27, True))) + 34
        fill = TEAL + (255,) if sel else (255, 255, 255, 255)
        outline = TEAL if sel else (46, 139, 128, 70)
        d.rounded_rectangle((x, 108, x + w, 164), radius=16, fill=fill, outline=outline, width=2)
        d.text((x + w / 2, 136), s, font=font(27, True), fill=WHITE if sel else INK2, anchor="mm")
        x += w + 12
    d.line((26, 184, 910, 184), fill=(15, 58, 39, 28), width=2)
    d.text((26, 204), "地名", font=font(19, True), fill=MUTED2)
    x = 90
    for s in ("省", "市", "区县", "乡镇", "村 / 社区"):
        x += chip(d, x, 197, s, px=18, h=36) + 8
    d.text((26, 254), "专名", font=font(19, True), fill=MUTED2)
    x = 90
    for s in ("自然地理", "景区名胜", "古称别称", "神话传说", "人名", "影视游戏"):
        x += chip(d, x, 247, s, px=18, h=36) + 8
    d.line((26, 298, 910, 298), fill=(15, 58, 39, 22), width=1)
    d.text((30, 334), "约 142 万条", font=font(38, True), fill=TEAL_D, anchor="lm")
    d.text((270, 336), "拼音主词库 · 2 字社区 / 村名与区划短名补齐 · 离线可用",
           font=font(21), fill=MUTED, anchor="lm")
    return img


def build_s2():
    el = []
    eyebrow(el, "01", "词库扩容：从村名到山川传说")
    title(el, "从村名社区，", "到山川传说。")
    el.append((dict_visual(), 72, 600, 0.35))
    bullets(el, [
        "五级地名：省 · 市 · 区县 · 乡镇 · 村 / 社区",
        "新增自然地理、景区名胜、历史古称与神话传说",
        "常用人名、影视、游戏、体育赛事词条一并补齐",
        "深圳岗厦 / 水围 / 皇岗 / 西丽等 2 字地名直接打出",
    ], 1004, at0=0.85, step=0.15, size=27, gap=62)
    return el


def input_visual():
    img = card(936, 468, radius=32)
    d = ImageDraw.Draw(img)
    # row 1: wubi root selection -> code composition
    d.text((30, 24), "五笔 · 长按选字根进入编码组合匹配", font=font(23, True), fill=TEAL_D)
    keys = [("Q", "金"), ("W", "人"), ("E", "月"), ("R", "白")]
    x = 30
    for i, (letter, root) in enumerate(keys):
        d.rounded_rectangle((x, 64, x + 88, 136), radius=14,
                            fill=(245, 251, 248, 255), outline=TEAL if i == 0 else (46, 139, 128, 70), width=2)
        d.text((x + 44, 84), root, font=font(20, True), fill=RED, anchor="mm")
        d.text((x + 44, 114), letter, font=font(22, True, True), fill=TEAL_D, anchor="mm")
        x += 98
    d.text((452, 100), "→ 进入组合匹配", font=font(21, True), fill=TEAL_D, anchor="lm")
    d.text((852, 100), "预览按所选字根显示", font=font(18), fill=MUTED, anchor="rm")
    d.line((30, 160, 906, 160), fill=(15, 58, 39, 24), width=2)
    # row 2: per-char commit finish
    d.text((30, 180), "9 键逐字确认 · 空格 / 回车 / 标点收尾提交", font=font(23, True), fill=TEAL_D)
    chips = [("你", True), ("好", True), ("预览", False)]
    x = 30
    for s, done in chips:
        w = 84 if len(s) == 1 else 106
        d.rounded_rectangle((x, 220, x + w, 272), radius=14,
                            fill=TEAL + (255,) if done else (255, 255, 255, 255),
                            outline=TEAL if done else (46, 139, 128, 80), width=2)
        d.text((x + w / 2, 246), s, font=font(23, True), fill=WHITE if done else TEAL_D, anchor="mm")
        x += w + 12
    d.text((350, 246), "→ 不再停在预览无法上屏", font=font(21, True), fill=TEAL_D, anchor="lm")
    d.text((852, 246), "残余键无候选也可收尾", font=font(17), fill=MUTED, anchor="rm")
    d.line((30, 298, 906, 298), fill=(15, 58, 39, 24), width=2)
    # row 3: popup default + split/0 fixes
    d.text((30, 318), "弹层默认小写字母 · 不再误出阿拉伯数字", font=font(23, True), fill=TEAL_D)
    items = ["A", "B", "C", "a", "b", "c", "2"]
    x = 30
    for i, s in enumerate(items):
        sel = i == 3
        d.rounded_rectangle((x, 358, x + 58, 410), radius=14,
                            fill=TEAL + (255,) if sel else (255, 255, 255, 255),
                            outline=TEAL if sel else (46, 139, 128, 70), width=2)
        d.text((x + 29, 384), s, font=font(22, True), fill=WHITE if sel else INK2, anchor="mm")
        x += 66
    d.text((520, 384), "分词键仅空闲打 1 · 0 键直提", font=font(19, True), fill=INK2, anchor="lm")
    d.text((30, 430), "9 / 14 / 26 键统一默认小写；分词格不弹层；数字 / 符号仍可横滑选择",
           font=font(18), fill=MUTED, anchor="lm")
    return img


def build_s3():
    el = []
    eyebrow(el, "02", "输入体验：少误触，少卡住")
    title(el, "手指更从容，", "打字更跟手。")
    el.append((input_visual(), 72, 584, 0.35))
    bullets(el, [
        "五笔长按选字根进编码组合匹配，不再直接上屏",
        "9 键逐字确认残余无候选时，空格 / 回车 / 标点收尾提交",
        "弹层默认选小写字母，长按稍久不再弹出阿拉伯数字",
        "9 键分词键仅真正空闲打 1；Android 右列 0 键直提 0",
    ], 1074, at0=0.85, step=0.15, size=26, gap=60)
    return el


def lightweight_card():
    img = card(459, 292, radius=30)
    d = ImageDraw.Draw(img)
    d.text((24, 22), "三档安装包", font=font(27, True), fill=INK)
    d.text((24, 68), "完整 / 普通 / 基础", font=font(21), fill=MUTED)
    d.text((24, 112), "全部 < 100 MB", font=font(37, True), fill=TEAL_D)
    d.text((24, 174), "完整包 = 普通包轻量全量词库", font=font(20, True), fill=INK2)
    d.text((24, 212), "语音引擎与模型按需下载", font=font(20), fill=MUTED)
    d.text((24, 248), "升级保留，不重复下载", font=font(20), fill=MUTED)
    return img


def speech_card():
    img = card(459, 292, radius=30)
    d = ImageDraw.Draw(img)
    d.text((24, 22), "语音输入，按需下载", font=font(26, True), fill=INK)
    d.rounded_rectangle((24, 72, 435, 156), radius=16, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 70), width=2)
    d.text((42, 96), "本地离线识别 · 音频不落盘", font=font(19, True), fill=INK2, anchor="lm")
    d.rounded_rectangle((42, 114, 166, 144), radius=15, fill=TEAL + (255,))
    d.text((104, 129), "下载", font=font(17, True), fill=WHITE, anchor="mm")
    d.text((184, 129), "跨升级保留", font=font(17), fill=MUTED, anchor="lm")
    d.text((24, 180), "Android 引擎加载修复", font=font(20, True), fill=TEAL_D)
    d.text((24, 214), "下载后即用，不再提示未就绪", font=font(19), fill=INK2)
    d.text((24, 248), "旧引擎目录自动失效并引导重下", font=font(18), fill=MUTED)
    return img


def build_s4():
    el = []
    eyebrow(el, "03", "轻量安装与按需语音")
    title(el, "装得更轻，", "用得更完整。")
    el.append((lightweight_card(), 72, 600, 0.35))
    el.append((speech_card(), 549, 600, 0.50))
    nix = card(936, 76, radius=24, fill=(46, 139, 128, 28))
    d = ImageDraw.Draw(nix)
    d.text((468, 38), "新增 Nix / NixOS 源码包：fcitx5 插件 + 桌面应用，功能对齐 Linux 包",
           font=font(22, True), fill=TEAL_D, anchor="mm")
    el.append((nix, 72, 922, 0.70))
    bullets(el, [
        "三档均不内置语音模型：完整 / 普通 / 基础全部低于 100 MB",
        "引擎与模型按需下载、跨升级保留，逐文件 SHA-256 校验",
        "Android 下载的语音引擎即装即用，不再误报未就绪",
        "Nix / NixOS 从源码构建同一套 fcitx5 插件与桌面应用",
    ], 1052, at0=0.90, step=0.15, size=25, gap=61)
    return el


def transfer_visual():
    img = card(936, 360, radius=32)
    d = ImageDraw.Draw(img)
    d.text((34, 24), "跨设备传输", font=font(21, True), fill=MUTED2)
    d.rounded_rectangle((764, 16, 904, 54), radius=19, fill=TEAL + (255,))
    d.text((834, 35), "2 GiB/s", font=font(21, True, True), fill=WHITE, anchor="mm")
    for i, s in enumerate(("手机", "平板", "电脑")):
        x = 34 + i * 132
        d.rounded_rectangle((x, 82, x + 112, 134), radius=16,
                            fill=(245, 251, 248, 255), outline=(46, 139, 128, 78), width=2)
        d.text((x + 56, 108), s, font=font(22, True), fill=TEAL_D, anchor="mm")
    d.text((430, 108), "↔", font=font(34, True), fill=TEAL, anchor="mm")
    d.rounded_rectangle((494, 82, 904, 134), radius=17, fill=(46, 139, 128, 22))
    d.text((699, 108), "一对多自动连接 · 已配自动重连", font=font(21, True), fill=TEAL_D, anchor="mm")
    d.line((34, 158, 904, 158), fill=(15, 58, 39, 26), width=2)
    d.text((34, 176), "新设备 6 位确认码", font=font(19, True), fill=MUTED2)
    bw, bh, bgap, bx, by = 62, 62, 10, 34, 204
    for i, ch in enumerate("482913"):
        x = bx + i * (bw + bgap)
        d.rounded_rectangle((x, by, x + bw, by + bh), radius=15,
                            fill=(245, 251, 248, 255), outline=(46, 139, 128, 95), width=2)
        d.text((x + bw / 2, by + bh / 2), ch, font=font(32, True, True), fill=INK, anchor="mm")
    d.rounded_rectangle((514, 204, 904, 266), radius=18, fill=(46, 139, 128, 22))
    d.text((709, 220), "默认接收开关 · 自动保存到接收目录", font=font(18, True), fill=TEAL_D, anchor="mm")
    d.text((709, 246), "撤销设备持久生效 · 防冒名与限流", font=font(18), fill=INK2, anchor="mm")
    d.text((34, 292), "不覆盖同名文件 · 校验路径与大小写 · 独立临时目录", font=font(20), fill=MUTED)
    d.text((34, 326), "抓取 + 传输限速上限 2 GiB/s · 断开即停", font=font(18), fill=MUTED2)
    return img


def build_s5():
    el = []
    eyebrow(el, "04", "跨设备传输：更快更稳更安全")
    title(el, "传得更快，", "连得更安心。")
    el.append((transfer_visual(), 72, 604, 0.35))
    bullets(el, [
        "自动配对支持一对多，已配对设备自动重连",
        "新设备必须两端核对 6 位确认码，不再盲目信任未知设备",
        "默认接收可自动保存到接收目录，传输限速 2 GiB/s",
        "撤销设备持久生效；入站传输防覆盖、防路径穿越与冒名",
    ], 1000, at0=0.85, step=0.15, size=26, gap=62)
    return el


def build_s6():
    el = []
    eyebrow(el, "05", "数据与隐私：边界更清楚")
    title(el, "数据留在本机，", "用得更安心。")
    cards = [
        ("Windows 数据", ["按用户私有目录存储", "旧数据自动迁移", "卸载只删当前用户"]),
        ("TSF 候选通道", ["v3 双向令牌认证", "提权设置页降权启动", "点选候选立即上屏"]),
        ("下载与更新", ["引擎 / 模型 / 更新 SHA-256", "防路径穿越", "离线隐私政策内置"]),
        ("移动端隐私", ["Android 关闭系统备份", "日志不输出用户文本", "iOS 取消不误录 · 剪贴板仅内存"]),
    ]
    positions = [(72, 600), (549, 600), (72, 862), (549, 862)]
    for i, ((t, ls), (x, y)) in enumerate(zip(cards, positions)):
        el.append((fix_card(t, ls), x, y, 0.4 + i * 0.16))
    bullets(el, [
        "Windows 用户数据隔离，安装器 ACL 失败即中止，升级保留",
        "TSF 通道双向令牌认证；更新 / 引擎 / 模型全程哈希校验",
        "Android 关闭备份、日志去敏；iOS 语音取消不误录",
        "剪贴板兼容副本仅内存暂存，隐私政策应用内离线可读",
    ], 1122, at0=0.95, step=0.15, size=25, gap=58)
    return el


def build_s7():
    el = []
    eyebrow(el, "06", "智能联想与六端一致性")
    title(el, "候选更准，", "六端更顺手。")
    cards = [
        ("智能联想", ["词边界最长匹配 · 去噪", "语义后缀前缀去重", "繁体表 rank 修复"]),
        ("全端语言", ["英文源键 + 共享词表", "中文 / English 完整切换", "模板提示完整显示"]),
        ("细节补全", ["Android 中文标点开关", "fcitx5 插件未加载提示", "替换繁体词库清联想缓存"]),
        ("跨端统一", ["9 / 14 / 26 键弹层默认一致", "五笔长按选根三端同步", "分词键 0 / 1 行为统一"]),
    ]
    positions = [(72, 600), (549, 600), (72, 862), (549, 862)]
    for i, ((t, ls), (x, y)) in enumerate(zip(cards, positions)):
        el.append((fix_card(t, ls), x, y, 0.4 + i * 0.16))
    bullets(el, [
        "联想小表按词边界重建，过滤噪声，语义续接更准",
        "全端界面统一英文源键，中英文完整切换",
        "fcitx5 未加载有提示；Android 可开关中文标点",
        "Android / iOS / 鸿蒙输入细节与弹层行为保持一致",
    ], 1122, at0=0.95, step=0.15, size=25, gap=58)
    return el


def build_s8():
    el = []
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/cute.png")).convert("RGBA")
    pet = pet.resize((320, 320), Image.LANCZOS)
    el.append((pet, (W - 320) // 2, 270, 0.10))
    eyebrow(el, None, "小欧输入法 · 2026.12.30 — 2027.01.02", 640)
    l1 = txt("四天四版，", 88, INK, bold=True)
    el.append((l1, (W - l1.width) // 2, 700, 0.45))
    l2 = txt("每一次都更好用。", 82, TEAL_D, bold=True)
    el.append((l2, (W - l2.width) // 2, 802, 0.53))
    r1 = chips_row(("约 142 万词条", "三档 < 100 MB", "五笔更顺手", "9 键更稳"), px=22, padx=18)
    el.append((r1, (W - r1.width) // 2, 1000, 0.80))
    r2 = chips_row(("跨设备更稳", "数据更安心", "六端更一致", "Nix / NixOS"), px=22, padx=18)
    el.append((r2, (W - r2.width) // 2, 1082, 0.95))
    note = txt("开源 · 本地优先 · 离线可用 · 无账号 · 无广告 · 无遥测", 23, MUTED2)
    el.append((note, (W - note.width) // 2, 1180, 1.25))
    return el


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    base.DUR = DUR
    base.SCENES = SCENES
    base.BG = base.make_bg()
    base.HEADER = make_header()
    base.SCENE_ELS = [base.center_scene(fn()) for fn in
                      (build_s1, build_s2, build_s3, build_s4,
                       build_s5, build_s6, build_s7, build_s8)]
    if mode == "preview":
        out = os.path.join(HERE, "preview-milestone-2027-0102")
        os.makedirs(out, exist_ok=True)
        times = [float(x) for x in sys.argv[2:]] or [2.0, 8.2, 16.2, 24.2, 32.2, 40.2, 48.2, 56.2]
        for t in times:
            base.render_frame(t).save(os.path.join(out, f"t{t:05.2f}.png"))
        print("preview:", ", ".join(f"{t:.2f}s" for t in times))
        return
    if mode == "full":
        frames = os.path.join(HERE, "frames-milestone-2027-0102")
        os.makedirs(frames, exist_ok=True)
        total = int(round(DUR * FPS))
        for i in range(total):
            base.render_frame(i / FPS).save(os.path.join(frames, f"{i:05d}.jpg"), quality=95)
            if i % 180 == 0:
                print(f"frame {i}/{total}", flush=True)
        base.render_frame(56.2).save(os.path.join(HERE, "poster-milestone-2027-01-02.png"))
        print("frames done:", total)
        subprocess.run([sys.executable, os.path.join(HERE, "audio_milestone_2027_0102.py")], check=True)
        out = os.path.join(HERE, "opi-update-2026-12-30-to-2027-01-02-9x16.mp4")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(FPS), "-i", os.path.join(frames, "%05d.jpg"),
            "-i", os.path.join(HERE, "audio-milestone-2027-0102.wav"),
            "-c:v", "libx264", "-preset", "medium", "-crf", "17",
            "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.2",
            "-movflags", "+faststart",
            "-c:a", "aac", "-b:a", "192k", "-shortest", out,
        ], check=True)
        print("encoded:", out)
        import shutil
        shutil.rmtree(frames, ignore_errors=True)


if __name__ == "__main__":
    main()
