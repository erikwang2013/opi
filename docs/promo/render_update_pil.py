#!/usr/bin/env python3
"""Render the 9:16 v1.31.21 update video with Pillow (no browser needed).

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
    x, y = size / 2, size / 2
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
        # centered eyebrow for closing scene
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
    el.append((txt("这两天，", 114, INK, bold=True), 72, 330, 0.25))
    el.append((txt("我们修了很多。", 114, TEAL_D, bold=True), 72, 478, 0.42))
    el.append((txt("从五笔输入，到跨设备传输，", 37, MUTED), 72, 688, 0.72))
    el.append((txt("再到全端的稳定与安全。", 37, MUTED), 72, 744, 0.82))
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
    el.append((hero, 180, 790, 0.65))
    chips = [pill(s) for s in ("更顺手", "更快速", "更安全")]
    gap = 18
    total = sum(c.width for c in chips) + gap * 2
    row = Image.new("RGBA", (total, max(c.height for c in chips)), (0, 0, 0, 0))
    x = 0
    for c in chips:
        overlay(row, c, (x, 0)); x += c.width + gap
    el.append((row, (W - total) // 2, 1320, 1.20))
    note = txt("只看结果，不讲黑话。", 23, MUTED2)
    el.append((note, (W - note.width) // 2, 1420, 1.60))
    return el


ROOT_ROWS = [
    "金Q 人W 月E 白R 禾T 言Y 立U 水I 火O 之P",
    "工A 木S 大D 土F 王G 目H 日J 口K 田L",
    "纟X 又C 女V 子B 已N 山M",
]


def keyboard_el():
    cw, ch = 936, 400
    img = card(cw, ch, radius=36)
    d = ImageDraw.Draw(img)
    kw, kh, gap = 82, 108, 9
    for ri, row in enumerate(ROOT_ROWS):
        keys = row.split()
        row_w = len(keys) * kw + (len(keys) - 1) * gap
        x0 = (cw - row_w) // 2
        y0 = 26 + ri * (kh + 12)
        for ki, key in enumerate(keys):
            root, letter = key[0], key[1]
            x = x0 + ki * (kw + gap)
            d.rounded_rectangle((x, y0, x + kw, y0 + kh), radius=17,
                                fill=(246, 251, 248, 255), outline=(46, 139, 128, 78), width=2)
            d.line((x + 10, y0 + kh - 4, x + kw - 10, y0 + kh - 4), fill=(46, 139, 128, 36), width=3)
            d.text((x + kw / 2, y0 + 34), root, font=font(23, False), fill=RED, anchor="mm")
            d.text((x + kw / 2, y0 + 74), letter, font=font(27, True, True), fill=TEAL_D, anchor="mm")
    return img


def build_s2():
    el = []
    eyebrow(el, "01", "五笔更直观")
    title(el, "键面上，", "直接看字根。")
    el.append((keyboard_el(), 72, 600, 0.35))
    pc = card(936, 190)
    d = ImageDraw.Draw(pc)
    d.text((28, 22), "纯五笔输入预览", font=font(20, True), fill=MUTED2)
    old = txt("wqvb", 38, MUTED2, bold=True, mono=True)
    overlay(pc, old, (28, 84))
    d = ImageDraw.Draw(pc)
    d.line((28, 84 + old.height // 2, 28 + old.width - 6, 84 + old.height // 2), fill=(217, 85, 63, 160), width=3)
    d.text((168, 96), "→", font=font(38, True), fill=TEAL)
    d.text((244, 88), "人", font=font(48, True), fill=TEAL_D)
    d.text((304, 88), "金", font=font(48, True), fill=RED)
    d.text((364, 88), "女", font=font(48, True), fill=TEAL_D)
    d.text((424, 88), "子", font=font(48, True), fill=TEAL_D)
    d.text((512, 112), "不再是长串英文，键位组合一眼看懂", font=font(24), fill=MUTED)
    el.append((pc, 72, 1024, 0.85))
    bullets(el, [
        "26 键键面直接标出每键主字根",
        "纯五笔预览按字根组合显示，混输保留原缓冲",
        "Android · iOS · 鸿蒙同步更新",
    ], 1268, at0=1.22, step=0.14, size=29, gap=63)
    return el


def device_row():
    img = Image.new("RGBA", (936, 140), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    names = [("PC", "已连接"), ("手机", "已连接"), ("平板", "已连接")]
    dw, dh = 164, 126
    gap = 78
    total = 3 * dw + 2 * gap
    x0 = (936 - total) // 2
    for i, (ico, name) in enumerate(names):
        x = x0 + i * (dw + gap)
        d.rounded_rectangle((x, 4, x + dw, 4 + dh), radius=26, fill=(255, 255, 255, 235),
                            outline=LINE, width=2)
        d.text((x + dw / 2, 48), ico, font=font(25, True), fill=TEAL, anchor="mm")
        d.text((x + dw / 2, 92), name, font=font(24, True), fill=INK2, anchor="mm")
        if i < 2:
            lx = x + dw + 12
            d.rounded_rectangle((lx, 62, lx + gap - 24, 66), radius=3, fill=(46, 139, 128, 60))
            for j in range(2):
                cx = lx + 14 + j * 26
                d.ellipse((cx - 6, 58, cx + 6, 70), fill=TEAL if j == 0 else RED)
    return img


def mini_card(title_s, lines):
    img = card(936, 142, radius=28)
    d = ImageDraw.Draw(img)
    d.text((28, 20), title_s, font=font(31, True), fill=INK)
    for i, line in enumerate(lines):
        d.text((28, 66 + i * 36), line, font=font(25), fill=MUTED)
    return img


def build_s3():
    el = []
    eyebrow(el, "02", "跨设备更省事")
    title(el, "多台设备，", "一次就好。")
    el.append((device_row(), 72, 596, 0.35))
    cards = [
        mini_card("一对多自动配对", ["新设备上线，自动和所有在线设备互信连接，", "不用一台台确认。"]),
        mini_card("「默认接收」开关", ["打开后，已配对设备发来的文件直接进接收目录；", "默认关闭，由你决定。"]),
        mini_card("传输更快", ["发送端不再空等，限速上限提到 2 GiB/s，", "局域网传输贴近线速。"]),
    ]
    for i, c in enumerate(cards):
        el.append((c, 72, 772 + i * 160, 0.72 + i * 0.2))
    sp = card(936, 150, radius=28)
    d = ImageDraw.Draw(sp)
    d.text((28, 26), "局域网传输", font=font(26), fill=MUTED)
    d.text((908, 20), "最高 2 GiB/s", font=font(31, True), fill=TEAL_D, anchor="ra")
    d.rounded_rectangle((28, 94, 908, 112), radius=9, fill=(46, 139, 128, 32))
    d.rounded_rectangle((28, 94, 870, 112), radius=9, fill=TEAL)
    el.append((sp, 72, 1290, 1.55))
    return el


def build_s4():
    el = []
    eyebrow(el, "03", "文件更安全")
    title(el, "你的文件，", "不会被误伤。")
    files = Image.new("RGBA", (936, 190), (0, 0, 0, 0))
    d = ImageDraw.Draw(files)
    # old file
    d.rounded_rectangle((4, 4, 408, 184), radius=26, fill=(255, 255, 255, 240), outline=LINE, width=2)
    d.text((30, 26), "旧文件", font=font(20, True), fill=MUTED2)
    d.text((30, 70), "photo.jpg", font=font(32, True, True), fill=INK)
    d.text((30, 130), "保留", font=font(24, True), fill=TEAL_D)
    d.text((438, 76), "＋", font=font(38, True), fill=TEAL)
    d.rounded_rectangle((486, 4, 932, 184), radius=26, fill=(245, 251, 248, 245),
                        outline=(46, 139, 128, 130), width=2)
    d.text((512, 26), "新文件", font=font(20, True), fill=MUTED2)
    d.text((512, 70), "photo (1).jpg", font=font(32, True, True), fill=INK)
    d.text((512, 130), "自动改名", font=font(24, True), fill=TEAL_D)
    el.append((files, 72, 600, 0.4))
    bullets(el, [
        "接收同名文件不再覆盖，自动追加 (1)、(2)…",
        "每次传输独立临时目录，不截断已有的 .part 文件",
        "路径冲突与大小写重复提前拦下，传输超时会自动收尾",
        "撤销设备持久生效，不会被自动配对重新连回",
    ], 870, at0=0.95, step=0.15, size=30, gap=72)
    return el


def build_s5():
    el = []
    eyebrow(el, "04", "连接更放心")
    title(el, "看不见的地方，", "也补上了。")
    sh = card(936, 178, radius=30)
    d = ImageDraw.Draw(sh)
    d.rounded_rectangle((26, 48, 108, 130), radius=22, fill=(46, 139, 128, 30))
    d.line([(47, 88), (62, 104), (88, 70)], fill=TEAL_D, width=8, joint="curve")
    d.text((132, 34), "配对与连接加固", font=font(32, True), fill=INK)
    d.text((132, 84), "校验设备公钥、限制异常弹窗与高频请求，", font=font(25), fill=MUTED)
    d.text((132, 122), "防止冒名设备打扰。", font=font(25), fill=MUTED)
    el.append((sh, 72, 600, 0.4))
    bullets(el, [
        "256 KiB 文本即使包含特殊字符，也能正常收发",
        "重复的传输编号不会覆盖正在进行中的任务",
        "两台设备同时连接时，稳定保留一条会话，不来回抖动",
        "传输卡住会自动超时，不再永久占住队列",
    ], 870, at0=0.85, step=0.15, size=30, gap=72)
    return el


def fix_card(title_s, lines):
    img = card(459, 260, radius=28)
    d = ImageDraw.Draw(img)
    d.text((24, 26), title_s, font=font(27, True), fill=TEAL_D)
    for i, line in enumerate(lines):
        d.text((24, 88 + i * 42), line, font=font(25), fill=INK2)
    return img


def build_s6():
    el = []
    eyebrow(el, "05", "各端细节修复")
    title(el, "你遇到的小毛病，", "一个个修掉。")
    cards = [
        ("Android", ["文本长度提示按真实字节计算；", "导出词库失败不再清空剪贴板；", "自定义短语加载时不再误清空。"]),
        ("鸿蒙", ["关闭剪贴板开关后，不再被远端", "文本写入系统剪贴板。"]),
        ("iOS / macOS", ["点接收后立即显示传输中，不再重复", "弹按钮或误点失败；iOS 新增传输", "总开关，关闭即停。"]),
        ("桌面端", ["剪贴板与文本发送统一按真实", "字节上限校验，和内核口径一致。"]),
    ]
    positions = [(72, 600), (549, 600), (72, 884), (549, 884)]
    for i, ((t, ls), (x, y)) in enumerate(zip(cards, positions)):
        el.append((fix_card(t, ls), x, y, 0.4 + i * 0.2))
    return el


def build_s7():
    el = []
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/cute.png")).convert("RGBA").resize((340, 340), Image.LANCZOS)
    el.append((pet, (W - 340) // 2, 280, 0.10))
    eyebrow(el, None, "小欧输入法 · v1.31.21", 660)
    el.append((txt("输入更顺手，", 88, INK, bold=True), (W - txt("输入更顺手，", 88, INK, True).width) // 2, 720, 0.45))
    t2 = txt("传输更安心。", 88, TEAL_D, bold=True)
    el.append((t2, (W - t2.width) // 2, 822, 0.53))
    chips = [pill(s) for s in ("五笔字根", "一对多配对", "默认接收", "安全加固")]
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
    d.text((1008, 78), "UPDATE · v1.31.21", font=font(20, True, True), fill=MUTED2, anchor="rm")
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
