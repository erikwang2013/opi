#!/usr/bin/env python3
"""Render the 9:16 v1.31.22 update video with Pillow (no browser needed).

Usage:
  python3 render_update_pil.py preview 1.8 6.2 11.5 16.5 21.5 26.0 30.4
  python3 render_update_pil.py full
"""
import math
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
W, H = 1080, 1920
FPS = 30
DUR = 32.0
SCENES = [0.0, 3.4, 8.2, 14.0, 19.2, 24.0, 28.4]

PAPER = (251, 250, 246)
INK = (18, 58, 44)
INK2 = (36, 78, 64)
TEAL = (46, 139, 128)
TEAL_D = (30, 107, 99)
RED = (217, 85, 63)
MUTED = (78, 115, 98)
MUTED2 = (107, 135, 121)
WHITE = (255, 255, 255)
LINE = (15, 58, 39, 34)

NOTO_B = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
NOTO_R = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
MONO_B = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
MEMO = {}


def font(px, bold=False, mono=False):
    key = (px, bold, mono)
    if key not in MEMO:
        path = MONO_B if mono else (NOTO_B if bold else NOTO_R)
        MEMO[key] = ImageFont.truetype(path, px)
    return MEMO[key]


def txt(s, px, fill, bold=False, mono=False, alpha=255):
    f = font(px, bold, mono)
    l, t, r, b = f.getbbox(s)
    img = Image.new("RGBA", (max(1, r - l) + 6, max(1, b - t) + 6), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    col = fill + (alpha,) if len(fill) == 3 else fill
    d.text((3 - l, 3 - t), s, font=f, fill=col)
    return img


def overlay(dst, img, xy):
    dst.alpha_composite(img, (int(xy[0]), int(xy[1])))


def card(w, h, fill=(255, 255, 255, 238), outline=LINE, radius=34, sw=2):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((1, 1, w - 2, h - 2), radius=radius, fill=fill, outline=outline, width=sw)
    return img


def check_badge(size=34):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, size - 1, size - 1), fill=TEAL + (255,))
    d.line([(size * .27, size * .52), (size * .44, size * .69), (size * .74, size * .34)],
           fill=WHITE, width=max(3, size // 8), joint="curve")
    return img


def pill(s, px=28, padx=30, pady=14, bg=(255, 255, 255, 225), fg=INK2, outline=LINE):
    timg = txt(s, px, fg, bold=True)
    w = timg.width + padx * 2 - 6
    h = timg.height + pady * 2 - 6
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((1, 1, w - 2, h - 2), radius=h // 2, fill=bg, outline=outline, width=2)
    overlay(img, timg, (padx - 3, pady - 3))
    return img


def eyebrow(scene_els, num, label, y=224):
    parts = []
    if num:
        nimg = txt(num, 21, WHITE, bold=True, mono=True)
        pw, ph = nimg.width + 22, 38
        badge = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        d = ImageDraw.Draw(badge)
        d.rounded_rectangle((0, 0, pw - 1, ph - 1), radius=12, fill=TEAL + (255,))
        overlay(badge, nimg, ((pw - nimg.width) // 2, (ph - nimg.height) // 2))
        parts.append(badge)
    line = Image.new("RGBA", (30, 3), TEAL + (255,))
    timg = txt(label, 24, TEAL_D, bold=True)
    total = line.width + 14 + (parts[0].width + 14 if parts else 0) + timg.width
    row = Image.new("RGBA", (total, max(38, timg.height)), (0, 0, 0, 0))
    x = 0
    overlay(row, line, (x, row.height // 2 - 1)); x += line.width + 14
    if parts:
        overlay(row, parts[0], (x, (row.height - parts[0].height) // 2)); x += parts[0].width + 14
    overlay(row, timg, (x, (row.height - timg.height) // 2))
    if num:
        scene_els.append((row, 72, y, 0.05))
    else:
        scene_els.append((row, (W - row.width) // 2, y, 0.30))


def title(scene_els, line1, line2, y=292, px=88, at=0.15):
    scene_els.append((txt(line1, px, INK, bold=True), 72, y, at))
    scene_els.append((txt(line2, px, TEAL_D, bold=True), 72, y + int(px * 1.12), at + 0.08))


def bullets(scene_els, lines, y, at0=0.85, step=0.15, size=30, gap=64, width=930):
    for i, s in enumerate(lines):
        timg = txt(s, size, INK2, bold=False)
        row = Image.new("RGBA", (width, max(timg.height, 36)), (0, 0, 0, 0))
        badge = check_badge(34)
        overlay(row, badge, (0, 2))
        overlay(row, timg, (50, 1))
        scene_els.append((row, 72, y + i * gap, at0 + i * step))


def build_s1():
    el = []
    eyebrow(el, None, "2026.12.30 — 12.31 更新速览", 250)
    el.append((txt("这次更新，", 112, INK, bold=True), 72, 330, 0.25))
    el.append((txt("更懂中文。", 112, TEAL_D, bold=True), 72, 470, 0.42))
    el.append((txt("从全国地名机构词库，到全端语言切换，", 35, MUTED), 72, 676, 0.72))
    el.append((txt("再到更安心的连接与更清楚的表情。", 35, MUTED), 72, 730, 0.82))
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
    el.append((hero, 180, 780, 0.65))
    chips = [pill(s) for s in ("查得全", "切得顺", "连得稳")]
    gap = 18
    total = sum(c.width for c in chips) + gap * 2
    row = Image.new("RGBA", (total, max(c.height for c in chips)), (0, 0, 0, 0))
    x = 0
    for c in chips:
        overlay(row, c, (x, 0)); x += c.width + gap
    el.append((row, (W - total) // 2, 1310, 1.20))
    note = txt("本地优先 · 离线可用 · 看得见的提升", 23, MUTED2)
    el.append((note, (W - note.width) // 2, 1410, 1.60))
    return el


def dict_visual():
    img = card(936, 286, radius=32)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((26, 24, 910, 96), radius=18, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 78), width=2)
    d.text((48, 48), "shanghaishi", font=font(32, True, True), fill=TEAL_D, anchor="lm")
    d.line((268, 48, 268, 72), fill=TEAL, width=3)
    d.text((884, 50), "拼音输入", font=font(20), fill=MUTED2, anchor="rm")
    cands = [("上海市", True), ("上海市浦东新区", False), ("上海市人民政府", False)]
    x = 26
    for s, sel in cands:
        w = int(d.textlength(s, font=font(28, True))) + 32
        fill = TEAL + (255,) if sel else (255, 255, 255, 255)
        outline = TEAL if sel else (46, 139, 128, 70)
        d.rounded_rectangle((x, 116, x + w, 174), radius=16, fill=fill, outline=outline, width=2)
        d.text((x + w / 2, 145), s, font=font(28, True), fill=WHITE if sel else INK2, anchor="mm")
        x += w + 14
    d.line((26, 198, 910, 198), fill=(15, 58, 39, 28), width=2)
    d.text((28, 222), "覆盖范围", font=font(20, True), fill=MUTED2)
    tags = ["省", "市", "区县", "乡镇", "政府", "政务", "公共机构"]
    x = 132
    for s in tags:
        w = int(d.textlength(s, font=font(21, True))) + 26
        d.rounded_rectangle((x, 214, x + w, 252), radius=19, fill=(46, 139, 128, 26),
                            outline=(46, 139, 128, 70), width=1)
        d.text((x + w / 2, 233), s, font=font(21, True), fill=TEAL_D, anchor="mm")
        x += w + 10
    return img


def build_s2():
    el = []
    eyebrow(el, "01", "地名与机构词库")
    title(el, "全国地名、机构名，", "张口就来。")
    el.append((dict_visual(), 72, 604, 0.35))
    bullets(el, [
        "新增全国省、市、区县、乡镇四级地名",
        "覆盖政府、政务与公共机构名称",
        "重建拼音主词库与联想表，离线可用",
    ], 970, at0=0.85, step=0.16, size=30, gap=68)
    return el


def lang_visual():
    img = card(936, 316, radius=32)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((26, 24, 270, 74), radius=25, fill=TEAL + (255,))
    d.text((148, 49), "中文", font=font(26, True), fill=WHITE, anchor="mm")
    d.rounded_rectangle((282, 24, 520, 74), radius=25, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 80), width=2)
    d.text((401, 49), "English", font=font(26, True), fill=TEAL_D, anchor="mm")
    d.text((884, 50), "界面语言实时切换", font=font(20), fill=MUTED2, anchor="rm")
    pairs = [
        ("状态栏", "Status bar"),
        ("无障碍提示", "Accessibility"),
        ("通知文案", "Notifications"),
        ("文件选择器", "File picker"),
        ("贴纸标签", "Sticker labels"),
    ]
    for i, (zh, en) in enumerate(pairs):
        y = 98 + i * 40
        d.ellipse((30, y + 13, 42, y + 25), fill=TEAL)
        d.text((54, y + 18), zh, font=font(23, True), fill=INK2, anchor="lm")
        d.text((884, y + 18), en, font=font(22, True, True), fill=MUTED, anchor="rm")
        if i < len(pairs) - 1:
            d.line((30, y + 35, 900, y + 35), fill=(15, 58, 39, 20), width=1)
    return img


def build_s3():
    el = []
    eyebrow(el, "02", "全端中英文界面")
    title(el, "中文就中文，", "英文就英文。")
    el.append((lang_visual(), 72, 604, 0.35))
    bullets(el, [
        "全端界面文案统一英文源键，经共享词表切换",
        "支持 %s 模板，中英文提示都能完整显示",
        "状态栏、无障碍、通知、选择器、贴纸标签补齐",
    ], 990, at0=0.85, step=0.16, size=29, gap=68)
    return el


def pair_visual():
    img = card(936, 280, radius=32)
    d = ImageDraw.Draw(img)
    d.text((28, 24), "新设备连接", font=font(22, True), fill=MUTED2)
    d.text((908, 24), "两端核对", font=font(22, True), fill=TEAL_D, anchor="ra")
    digits = "482913"
    bw = 104
    gap = 20
    x0 = (936 - (bw * 6 + gap * 5)) // 2
    for i, ch in enumerate(digits):
        x = x0 + i * (bw + gap)
        d.rounded_rectangle((x, 70, x + bw, 170), radius=20,
                            fill=(245, 251, 248, 255), outline=(46, 139, 128, 95), width=2)
        d.text((x + bw / 2, 120), ch, font=font(52, True, True), fill=INK, anchor="mm")
    d.line((28, 198, 908, 198), fill=(15, 58, 39, 28), width=2)
    d.rounded_rectangle((28, 216, 392, 260), radius=22, fill=(46, 139, 128, 26))
    d.text((210, 238), "新设备需确认", font=font(23, True), fill=TEAL_D, anchor="mm")
    d.text((466, 238), "→", font=font(34, True), fill=TEAL, anchor="mm")
    d.rounded_rectangle((546, 216, 908, 260), radius=22, fill=(46, 139, 128, 26))
    d.text((727, 238), "已配对设备自动重连", font=font(23, True), fill=TEAL_D, anchor="mm")
    return img


def build_s4():
    el = []
    eyebrow(el, "03", "跨设备连接更安全")
    title(el, "自动连接，", "不再盲目信任。")
    el.append((pair_visual(), 72, 604, 0.35))
    bullets(el, [
        "自动连接不再自动信任未知设备",
        "新设备必须两端核对 6 位确认码",
        "已配对设备照常自动重连",
        "Windows 本机控制通道新增随机令牌认证",
    ], 950, at0=0.85, step=0.14, size=29, gap=64)
    return el


def privacy_card():
    img = card(459, 242, radius=30)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((24, 24, 92, 92), radius=22, fill=(46, 139, 128, 30))
    d.rounded_rectangle((44, 50, 72, 76), radius=7, fill=TEAL_D)
    d.arc((42, 34, 74, 64), 180, 360, fill=TEAL_D, width=5)
    d.text((110, 28), "隐私政策", font=font(29, True), fill=INK)
    d.text((110, 70), "应用内离线内置", font=font(24, True), fill=TEAL_D)
    d.text((26, 122), "Android · 桌面端", font=font(23), fill=MUTED)
    d.text((26, 164), "WebView 关闭脚本与文件访问", font=font(21), fill=MUTED)
    d.text((26, 196), "只允许打开站点内链接", font=font(21), fill=MUTED)
    return img


def sticker_card():
    img = card(459, 242, radius=30)
    d = ImageDraw.Draw(img)
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/cute.png")).convert("RGBA")
    pet = pet.resize((108, 108), Image.LANCZOS)
    img.alpha_composite(pet, (24, 22))
    d.text((146, 30), "自有表情", font=font(29, True), fill=INK)
    d.text((146, 72), "画质与 GIF 提升", font=font(24, True), fill=TEAL_D)
    d.text((26, 150), "小欧贴纸与表情更清晰", font=font(22), fill=MUTED)
    d.text((26, 186), "微信发送完整、更清楚", font=font(22), fill=MUTED)
    return img


def build_s5():
    el = []
    eyebrow(el, "04", "隐私与日常体验")
    title(el, "隐私看得见，", "表情更清楚。")
    el.append((privacy_card(), 72, 600, 0.35))
    el.append((sticker_card(), 549, 600, 0.50))
    bullets(el, [
        "Android 与桌面内置离线隐私政策页面",
        "WebView 关闭脚本、文件访问并限制站内导航",
        "自有表情与小欧贴纸画质、GIF 质量提升",
        "Windows 剪贴板多格式写入修复",
    ], 900, at0=0.80, step=0.14, size=28, gap=62)
    return el


def fix_card(title_s, lines):
    img = card(459, 232, radius=28)
    d = ImageDraw.Draw(img)
    d.text((24, 24), title_s, font=font(28, True), fill=TEAL_D)
    for i, line in enumerate(lines):
        d.text((24, 86 + i * 44), line, font=font(25), fill=INK2)
    return img


def build_s6():
    el = []
    eyebrow(el, "05", "细节修复")
    title(el, "小毛病，", "一个个修掉。")
    cards = [
        ("五笔 86 键帽", ["26 键键面完整显示多字根", "纯五笔预览按字根组合"]),
        ("皮肤面板", ["语言、布局、对比度修正", "动态皮肤背景断层修复"]),
        ("自有表情", ["贴纸与 GIF 更清晰", "微信发送更清楚"]),
        ("剪贴板", ["Windows 多格式写入修复", "复制内容更完整"]),
    ]
    positions = [(72, 604), (549, 604), (72, 868), (549, 868)]
    for i, ((t, ls), (x, y)) in enumerate(zip(cards, positions)):
        el.append((fix_card(t, ls), x, y, 0.4 + i * 0.18))
    return el


def build_s7():
    el = []
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/cute.png")).convert("RGBA").resize((340, 340), Image.LANCZOS)
    el.append((pet, (W - 340) // 2, 280, 0.10))
    eyebrow(el, None, "小欧输入法 · v1.31.22", 660)
    l1 = txt("打得更全，", 88, INK, bold=True)
    el.append((l1, (W - l1.width) // 2, 720, 0.45))
    l2 = txt("连得更安心。", 88, TEAL_D, bold=True)
    el.append((l2, (W - l2.width) // 2, 822, 0.53))
    chips = [pill(s, px=26, padx=24) for s in ("地名词库", "全端中英", "安全连接", "表情更清晰")]
    gap = 14
    total = sum(c.width for c in chips) + gap * (len(chips) - 1)
    row = Image.new("RGBA", (total, max(c.height for c in chips)), (0, 0, 0, 0))
    x = 0
    for c in chips:
        overlay(row, c, (x, 0)); x += c.width + gap
    el.append((row, (W - total) // 2, 1020, 0.80))
    note = txt("本地优先 · 无账号 · 无广告 · 无遥测", 24, MUTED2)
    el.append((note, (W - note.width) // 2, 1150, 1.15))
    return el


def make_bg():
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    arr = np.zeros((H, W, 3), np.float32)
    arr[:] = (251, 250, 246)
    glows = [
        (960, 40, 620, 520, (46, 139, 128), .16),
        (-40, 560, 560, 500, (245, 166, 180), .11),
        (540, 1960, 640, 480, (217, 85, 63), .07),
    ]
    for cx, cy, rx, ry, col, s in glows:
        g = np.exp(-(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) * 2.0) * s
        for c in range(3):
            arr[..., c] = arr[..., c] * (1 - g) + col[c] * g
    grid = (((xx.astype(int) % 38) ** 2 + (yy.astype(int) % 38) ** 2) < 5).astype(np.float32)
    mask = np.exp(-(((xx - 540) / 540) ** 2 + ((yy - 806) / 620) ** 2) * 2.2)
    grid = grid * mask * .35
    arr = arr * (1 - grid[..., None]) + np.array([15, 58, 39], np.float32) * grid[..., None] * .7
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def make_header():
    img = Image.new("RGBA", (W, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((72, 52, 122, 102), radius=15, fill=TEAL + (255,))
    d.text((97, 76), "O", font=font(30, True), fill=WHITE, anchor="mm")
    d.text((138, 77), "小欧输入法", font=font(30, True), fill=INK, anchor="lm")
    d.text((1008, 78), "UPDATE · v1.31.22", font=font(20, True, True), fill=MUTED2, anchor="rm")
    return img


BG = None
HEADER = None
SCENE_ELS = None


def center_scene(els, target=930, min_top=220, max_bottom=1720):
    top = min(y for _, _, y, _ in els)
    bot = max(y + im.height for im, _, y, _ in els)
    shift = int(round(target - (top + bot) / 2))
    shift = max(min_top - top, min(max_bottom - bot, shift))
    return [(im, x, y + shift, at) for im, x, y, at in els]


def ease(x):
    x = min(1.0, max(0.0, x))
    return 1 - (1 - x) ** 3


def render_frame(t):
    frame = BG.copy()
    for i, els in enumerate(SCENE_ELS):
        start = SCENES[i]
        end = SCENES[i + 1] if i + 1 < len(SCENES) else DUR + 1.0
        if t < start - 0.02 or t >= end:
            continue
        pin = ease((t - start) / 0.38)
        pout = ease((t - (end - 0.28)) / 0.28)
        sa = pin * (1 - pout)
        if sa <= 0.0:
            continue
        lt = t - start
        sdy = (1 - pin) * 56 - pout * 44
        for img, x, y, at in els:
            if lt < at:
                continue
            ea = min(1.0, max(0.0, (lt - at) / 0.22))
            ep = ease((lt - at) / 0.52)
            alpha = sa * ea
            if alpha <= 0.002:
                continue
            dy = int(round(sdy + (1 - ep) * 34))
            if alpha >= 0.998:
                frame.alpha_composite(img, (int(x), int(y) + dy))
            else:
                tmp = img.copy()
                r, g, b, a = tmp.split()
                tmp.putalpha(a.point(lambda v: int(v * alpha)))
                frame.alpha_composite(tmp, (int(x), int(y) + dy))
    header = HEADER.copy()
    frame.alpha_composite(header, (0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle((72, 144, 1008, 148), radius=2, fill=(15, 58, 39, 24))
    pw = max(4, int((1008 - 72) * min(1, t / DUR)))
    d.rounded_rectangle((72, 144, 72 + pw, 148), radius=2, fill=TEAL + (255,))
    return frame.convert("RGB")


def main():
    global BG, HEADER, SCENE_ELS
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    BG = make_bg()
    HEADER = make_header()
    SCENE_ELS = [center_scene(fn()) for fn in (build_s1, build_s2, build_s3, build_s4, build_s5, build_s6, build_s7)]
    if mode == "preview":
        out = os.path.join(HERE, "preview-update")
        os.makedirs(out, exist_ok=True)
        times = [float(x) for x in sys.argv[2:]] or [1.8, 6.2, 11.5, 16.5, 21.5, 26.0, 30.4]
        for t in times:
            render_frame(t).save(os.path.join(out, f"t{t:05.2f}.png"))
        print("preview:", ", ".join(f"{t:.2f}s" for t in times))
        return
    if mode == "full":
        frames = os.path.join(HERE, "frames-update")
        os.makedirs(frames, exist_ok=True)
        total = int(round(DUR * FPS))
        for i in range(total):
            render_frame(i / FPS).save(os.path.join(frames, f"{i:05d}.jpg"), quality=95)
            if i % 120 == 0:
                print(f"frame {i}/{total}", flush=True)
        render_frame(30.4).save(os.path.join(HERE, "poster-update.png"))
        print("frames done:", total)
        subprocess.run([sys.executable, os.path.join(HERE, "audio_update.py")], check=True)
        out = os.path.join(HERE, "opi-update-2026-12-31-9x16.mp4")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(FPS), "-i", os.path.join(frames, "%05d.jpg"),
            "-i", os.path.join(HERE, "audio-update.wav"),
            "-c:v", "libx264", "-preset", "medium", "-crf", "17",
            "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.2",
            "-movflags", "+faststart",
            "-c:a", "aac", "-b:a", "192k", "-shortest", out,
        ], check=True)
        print("encoded:", out)


if __name__ == "__main__":
    main()
