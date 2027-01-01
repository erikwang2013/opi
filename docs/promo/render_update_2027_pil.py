#!/usr/bin/env python3
"""Render the 9:16 2026.12.30–2027.01.01 update video with Pillow.

Usage:
  python3 render_update_2027_pil.py preview 1.8 6.8 13.5 19.5 25.8 32.5 38.8 44.0
  python3 render_update_2027_pil.py full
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
DUR = 46.0
SCENES = [0.0, 3.8, 10.6, 17.0, 22.8, 29.6, 36.4, 41.6]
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
    d.text((1008, 78), "UPDATE · 12.30 — 01.01", font=font(20, True, True), fill=MUTED2, anchor="rm")
    return img


def chip(d, x, y, s, px=20, h=38, active=False):
    f = font(px, True)
    w = int(d.textlength(s, font=f)) + 26
    fill = TEAL + (255,) if active else (46, 139, 128, 24)
    outline = TEAL if active else (46, 139, 128, 70)
    d.rounded_rectangle((x, y, x + w, y + h), radius=h // 2, fill=fill, outline=outline, width=1)
    d.text((x + w / 2, y + h / 2), s, font=f, fill=WHITE if active else TEAL_D, anchor="mm")
    return w


def chips_row(items, px=24, padx=22, pady=12, gap=14):
    chips = [pill(s, px=px, padx=padx, pady=pady) for s in items]
    total = sum(c.width for c in chips) + gap * (len(chips) - 1)
    row = Image.new("RGBA", (total, max(c.height for c in chips)), (0, 0, 0, 0))
    x = 0
    for c in chips:
        overlay(row, c, (x, 0))
        x += c.width + gap
    return row


def build_s1():
    el = []
    eyebrow(el, None, "2026.12.30 — 2027.01.01 更新速览", 250)
    el.append((txt("两天，把输入法", 104, INK, bold=True), 72, 334, 0.25))
    el.append((txt("又推进一大步。", 104, TEAL_D, bold=True), 72, 468, 0.42))
    el.append((txt("查得更全 · 装得更轻 · 五笔更顺手", 34, MUTED), 72, 668, 0.72))
    el.append((txt("连接更稳 · 数据更安心 · 隐私看得见", 34, MUTED), 72, 724, 0.82))
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/idle.png")).convert("RGBA")
    pet = pet.resize((430, 430), Image.LANCZOS)
    glow = Image.new("RGBA", (720, 620), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for r in range(300, 0, -12):
        gd.ellipse((360 - r, 310 - r * .8, 360 + r, 310 + r * .8),
                   fill=(46, 139, 128, int(1.4 * (1 - r / 300))))
    hero = Image.new("RGBA", (720, 620), (0, 0, 0, 0))
    overlay(hero, glow, (0, 0)); overlay(hero, pet, (145, 80))
    el.append((hero, 180, 800, 0.65))
    row = chips_row(("查得更全", "装得更轻", "用得更安心"))
    el.append((row, (W - row.width) // 2, 1320, 1.20))
    note = txt("本地优先 · 离线可用 · 无账号 · 无广告 · 无遥测", 23, MUTED2)
    el.append((note, (W - note.width) // 2, 1420, 1.60))
    return el


def dict_visual():
    img = card(936, 336, radius=32)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((26, 22, 910, 92), radius=18, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 78), width=2)
    d.text((48, 46), "shanghaishi", font=font(31, True, True), fill=TEAL_D, anchor="lm")
    d.line((268, 46, 268, 70), fill=TEAL, width=3)
    d.text((884, 48), "拼音输入", font=font(20), fill=MUTED2, anchor="rm")
    cands = [("上海市", True), ("上海市浦东新区", False), ("上海市人民政府", False)]
    x = 26
    for s, sel in cands:
        w = int(d.textlength(s, font=font(27, True))) + 30
        fill = TEAL + (255,) if sel else (255, 255, 255, 255)
        outline = TEAL if sel else (46, 139, 128, 70)
        d.rounded_rectangle((x, 112, x + w, 168), radius=16, fill=fill, outline=outline, width=2)
        d.text((x + w / 2, 140), s, font=font(27, True), fill=WHITE if sel else INK2, anchor="mm")
        x += w + 12
    d.line((26, 190, 910, 190), fill=(15, 58, 39, 28), width=2)
    d.text((28, 212), "地名", font=font(20, True), fill=MUTED2)
    x = 104
    for s in ("省", "市", "区县", "乡镇", "村 / 社区"):
        x += chip(d, x, 204, s, px=20, h=38) + 8
    d.text((28, 270), "专名", font=font(20, True), fill=MUTED2)
    x = 104
    for s in ("自然地理", "景区名胜", "古称别称", "神话传说", "人名影视游戏"):
        x += chip(d, x, 260, s, px=19, h=38) + 8
    return img


def build_s2():
    el = []
    eyebrow(el, "01", "词库扩容：全国地名与专名")
    title(el, "从全国村名，到", "山川与传说。")
    el.append((dict_visual(), 72, 604, 0.35))
    bullets(el, [
        "全国村名与社区名：省市区县乡镇村五级覆盖",
        "新增自然地理、景区名胜、历史古称与神话传说",
        "常用人名、影视、古今人物、娱乐、赛事与游戏",
        "主词库约 138 万条，联想表重建，离线可用",
    ], 978, at0=0.85, step=0.15, size=29, gap=66)
    return el


def compress_visual():
    img = card(936, 330, radius=32)
    d = ImageDraw.Draw(img)
    d.text((34, 24), "词库体积", font=font(21, True), fill=MUTED2)
    rows = [
        (74, "压缩前", "44.3 MB", 1.0, (217, 85, 63, 190)),
        (136, "压缩后", "31.1 MB", .70, TEAL + (255,)),
    ]
    for y, label, val, frac, col in rows:
        d.text((34, y + 21), label, font=font(24, True), fill=INK2, anchor="lm")
        x0, mw = 160, 560
        d.rounded_rectangle((x0, y, x0 + mw, y + 42), radius=14, fill=(15, 58, 39, 18))
        d.rounded_rectangle((x0, y, x0 + int(mw * frac), y + 42), radius=14, fill=col)
        d.text((x0 + mw + 18, y + 21), val, font=font(25, True), fill=TEAL_D, anchor="lm")
    d.text((34, 204), "整套词库 ↓ 约 30%", font=font(31, True), fill=TEAL_D)
    d.text((520, 210), "下载词库包 25.9 → 20.8 MB", font=font(22), fill=MUTED)
    x = 34
    for s in ("v2 源词库组合编码", "v3 去偏移码表", "英文词表压缩包"):
        x += chip(d, x, 264, s, px=19, h=40) + 10
    return img


def build_s3():
    el = []
    eyebrow(el, "02", "词库压缩：更小更强")
    title(el, "内容更多，", "体积反而更小。")
    el.append((compress_visual(), 72, 604, 0.35))
    bullets(el, [
        "源词库 + 组合编码：重复片段只存一份",
        "主词库 / 繁体 v2 紧凑；笔画 / 五笔 v3 去偏移",
        "英文词表压成 en_words.pack，中英文一起瘦身",
        "更小安装包：下载更快、启动更轻、占用更少",
    ], 970, at0=0.85, step=0.15, size=29, gap=66)
    return el


def wubi_visual():
    img = card(936, 340, radius=32)
    d = ImageDraw.Draw(img)
    d.text((34, 24), "五笔 86 · 长按字母键选字根", font=font(21, True), fill=MUTED2)
    keys = [("Q", "金"), ("W", "人"), ("E", "月"), ("R", "白"), ("T", "禾"), ("Y", "言")]
    kw, kh, gap, y0 = 104, 96, 28, 64
    x0 = (936 - (len(keys) * kw + (len(keys) - 1) * gap)) // 2
    for i, (letter, root) in enumerate(keys):
        x = x0 + i * (kw + gap)
        d.rounded_rectangle((x, y0, x + kw, y0 + kh), radius=18,
                            fill=(245, 251, 248, 255), outline=(46, 139, 128, 80), width=2)
        d.text((x + kw / 2, y0 + 32), root, font=font(24, True), fill=RED, anchor="mm")
        d.text((x + kw / 2, y0 + 70), letter, font=font(27, True, True), fill=TEAL_D, anchor="mm")
        if i == 0:
            d.rounded_rectangle((x - 3, y0 - 3, x + kw + 3, y0 + kh + 3), radius=20,
                                outline=TEAL, width=3)
    d.text((34, 188), "长按 Q → 该键全部字根", font=font(22, True), fill=TEAL_D)
    roots = ["金", "钅", "勺", "儿", "夕", "犭", "勹", "鱼", "氏"]
    bw, bh, bgap, by = 84, 70, 12, 232
    bx = (936 - (len(roots) * bw + (len(roots) - 1) * bgap)) // 2
    for i, ch in enumerate(roots):
        x = bx + i * (bw + bgap)
        fill = TEAL + (255,) if i == 0 else (255, 255, 255, 255)
        d.rounded_rectangle((x, by, x + bw, by + bh), radius=16, fill=fill,
                            outline=TEAL if i == 0 else (46, 139, 128, 70), width=2)
        d.text((x + bw / 2, by + bh / 2), ch, font=font(27, True),
               fill=WHITE if i == 0 else INK2, anchor="mm")
    return img


def build_s4():
    el = []
    eyebrow(el, "03", "五笔长按：全字根可选")
    title(el, "长按一键，", "字根一个不少。")
    el.append((wubi_visual(), 72, 604, 0.35))
    bullets(el, [
        "26 键键面显示主字根，纯五笔预览按字根组合",
        "长按任意字母键，弹出该键全部字根，点选即上屏",
        "Android / iOS / 鸿蒙 全端同步支持",
    ], 990, at0=0.85, step=0.16, size=29, gap=68)
    return el


def transfer_visual():
    img = card(936, 340, radius=32)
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
    d.text((699, 108), "一台发现 · 多台互联", font=font(22, True), fill=TEAL_D, anchor="mm")
    d.line((34, 156, 904, 156), fill=(15, 58, 39, 26), width=2)
    d.text((34, 174), "新设备 6 位确认码", font=font(19, True), fill=MUTED2)
    bw, bh, bgap, bx, by = 62, 62, 10, 34, 202
    for i, ch in enumerate("482913"):
        x = bx + i * (bw + bgap)
        d.rounded_rectangle((x, by, x + bw, by + bh), radius=15,
                            fill=(245, 251, 248, 255), outline=(46, 139, 128, 95), width=2)
        d.text((x + bw / 2, by + bh / 2), ch, font=font(32, True, True), fill=INK, anchor="mm")
    d.rounded_rectangle((514, 205, 904, 261), radius=18, fill=(46, 139, 128, 22))
    d.text((709, 233), "已配对设备自动重连", font=font(21, True), fill=TEAL_D, anchor="mm")
    d.text((34, 286), "默认接收开关 · 安全落盘 · 不覆盖同名文件", font=font(20), fill=MUTED)
    return img


def build_s5():
    el = []
    eyebrow(el, "04", "跨设备传输：更快更稳更安全")
    title(el, "传得更快，", "连得更安心。")
    el.append((transfer_visual(), 72, 604, 0.35))
    bullets(el, [
        "自动配对支持一对多，已配对设备自动重连",
        "新设备两端核对 6 位确认码，不再盲目信任未知设备",
        "文件传输限速上限 2 GiB/s，去掉发送前空等",
        "默认接收 + 安全落盘；拖拽区虚线框恢复显示",
    ], 970, at0=0.85, step=0.15, size=28, gap=64)
    return el


def persistence_card():
    img = card(459, 290, radius=30)
    d = ImageDraw.Draw(img)
    d.text((24, 24), "你的数据，升级不丢", font=font(27, True), fill=INK)
    for i, s in enumerate(("自定义短语", "学习词频", "语音引擎")):
        y = 78 + i * 42
        d.ellipse((26, y + 10, 38, y + 22), fill=TEAL)
        d.text((52, y + 16), s, font=font(23), fill=INK2, anchor="lm")
    d.line((24, 208, 435, 208), fill=(15, 58, 39, 22), width=1)
    d.text((24, 216), "按用户隔离 · 升级保留", font=font(21, True), fill=TEAL_D)
    d.text((24, 250), "卸载只删当前用户", font=font(19), fill=MUTED)
    return img


def speech_card():
    img = card(459, 290, radius=30)
    d = ImageDraw.Draw(img)
    d.text((24, 24), "语音引擎，按需下载", font=font(27, True), fill=INK)
    d.rounded_rectangle((24, 74, 435, 162), radius=16, fill=(245, 251, 248, 255),
                        outline=(46, 139, 128, 70), width=2)
    d.text((44, 100), "语音引擎未安装", font=font(21, True), fill=INK2, anchor="lm")
    d.rounded_rectangle((44, 120, 184, 151), radius=15, fill=TEAL + (255,))
    d.text((114, 135), "下载", font=font(18, True), fill=WHITE, anchor="mm")
    d.rounded_rectangle((198, 120, 338, 151), radius=15, fill=(255, 255, 255, 255),
                        outline=(46, 139, 128, 80), width=1)
    d.text((268, 135), "暂不", font=font(18, True), fill=TEAL_D, anchor="mm")
    d.text((24, 186), "首次安装 / 升级时提示", font=font(21, True), fill=TEAL_D)
    d.text((24, 220), "本地离线识别 · 音频不落盘", font=font(20), fill=MUTED)
    d.text((24, 248), "三档安装包均低于 100 MB", font=font(20, True), fill=TEAL_D)
    return img


def build_s6():
    el = []
    eyebrow(el, "05", "数据保留与按需语音")
    title(el, "你的习惯，", "升级也不丢。")
    el.append((persistence_card(), 72, 604, 0.35))
    el.append((speech_card(), 549, 604, 0.50))
    bullets(el, [
        "Windows 用户数据按 u-<hash> 隔离，升级保留",
        "旧版自动迁移；卸载只删当前用户，可保留数据",
        "三档都不内置语音模型：完整包 = 普通包轻量全量词库产物",
        "完整 / 普通 / 基础安装包全部低于 100 MB；引擎与模型按需下载",
    ], 950, at0=0.85, step=0.14, size=27, gap=62)
    return el


def fix_card(title_s, lines):
    img = card(459, 232, radius=28)
    d = ImageDraw.Draw(img)
    d.text((24, 24), title_s, font=font(28, True), fill=TEAL_D)
    for i, line in enumerate(lines):
        d.text((24, 86 + i * 44), line, font=font(24), fill=INK2)
    return img


def build_s7():
    el = []
    eyebrow(el, "06", "语言、联想、隐私与细节")
    title(el, "六端更一致，", "细节更顺手。")
    cards = [
        ("界面语言", ["英文源键 + 共享词表", "中文 / English 完整切换"]),
        ("智能联想", ["词边界最长匹配 · 去噪", "语义后缀去重，续接更准"]),
        ("安全加固", ["TSF v3 双向令牌认证", "更新 / 引擎 SHA-256 校验"]),
        ("细节修复", ["Android 关备份与日志去敏", "iOS 取消不误录 · 剪贴板暂存"]),
    ]
    positions = [(72, 604), (549, 604), (72, 868), (549, 868)]
    for i, ((t, ls), (x, y)) in enumerate(zip(cards, positions)):
        el.append((fix_card(t, ls), x, y, 0.4 + i * 0.18))
    bullets(el, [
        "全端界面文案统一英文源键，中英文完整切换",
        "联想小表按词边界重建，语义后缀去重，噪声更少",
        "TSF v3 双向令牌认证 · Windows ACL 失败中止安装",
        "按用户隔离数据 · 更新/模型 SHA-256 校验 · 离线隐私",
    ], 1120, at0=0.95, step=0.15, size=26, gap=58)
    return el


def build_s8():
    el = []
    pet = Image.open(os.path.join(ROOT, "shared/pet/stickers/cute.png")).convert("RGBA").resize((340, 340), Image.LANCZOS)
    el.append((pet, (W - 340) // 2, 270, 0.10))
    eyebrow(el, None, "小欧输入法 · 2027.01.01 更新速览", 650)
    l1 = txt("查得更全，", 88, INK, bold=True)
    el.append((l1, (W - l1.width) // 2, 710, 0.45))
    l2 = txt("用得更轻。", 88, TEAL_D, bold=True)
    el.append((l2, (W - l2.width) // 2, 812, 0.53))
    r1 = chips_row(("138 万词条", "词库瘦身 30%", "五笔全字根"), px=23, padx=20)
    el.append((r1, (W - r1.width) // 2, 1000, 0.80))
    r2 = chips_row(("三档 <100 MB", "安全加固", "按用户隔离", "按需语音"), px=22, padx=18)
    el.append((r2, (W - r2.width) // 2, 1076, 0.95))
    note = txt("开源 · 本地优先 · 离线可用 · 无账号 · 无广告 · 无遥测", 24, MUTED2)
    el.append((note, (W - note.width) // 2, 1168, 1.25))
    return el


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    base.DUR = DUR
    base.SCENES = SCENES
    base.BG = base.make_bg()
    base.HEADER = make_header()
    base.SCENE_ELS = [base.center_scene(fn()) for fn in
                      (build_s1, build_s2, build_s3, build_s4, build_s5, build_s6, build_s7, build_s8)]
    if mode == "preview":
        out = os.path.join(HERE, "preview-update-2027")
        os.makedirs(out, exist_ok=True)
        times = [float(x) for x in sys.argv[2:]] or [1.8, 6.8, 13.5, 19.5, 25.8, 32.5, 38.8, 44.0]
        for t in times:
            base.render_frame(t).save(os.path.join(out, f"t{t:05.2f}.png"))
        print("preview:", ", ".join(f"{t:.2f}s" for t in times))
        return
    if mode == "full":
        frames = os.path.join(HERE, "frames-update-2027")
        os.makedirs(frames, exist_ok=True)
        total = int(round(DUR * FPS))
        for i in range(total):
            base.render_frame(i / FPS).save(os.path.join(frames, f"{i:05d}.jpg"), quality=95)
            if i % 120 == 0:
                print(f"frame {i}/{total}", flush=True)
        base.render_frame(44.0).save(os.path.join(HERE, "poster-update-2027-01-01.png"))
        print("frames done:", total)
        subprocess.run([sys.executable, os.path.join(HERE, "audio_update_2027.py")], check=True)
        out = os.path.join(HERE, "opi-update-2027-01-01-9x16.mp4")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(FPS), "-i", os.path.join(frames, "%05d.jpg"),
            "-i", os.path.join(HERE, "audio-update-2027.wav"),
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
