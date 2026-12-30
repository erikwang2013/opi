#!/usr/bin/env python3
"""Render the opi 9:16 promo: Playwright frames -> ffmpeg + synthesized audio.

Usage:
  python3 render.py preview 1.5 4.8 7.6 10.6 14.2   # stills into preview/
  python3 render.py full                             # frames/ + audio.wav + opi-promo-9x16.mp4
"""
import os
import subprocess
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
HTML = "file://" + os.path.join(HERE, "index.html")
FPS = 30
DUR = 15.0
W, H = 1080, 1920


def snap(page, t, path, jpeg=False):
    page.evaluate("t => window.render(t)", t)
    if jpeg:
        page.screenshot(path=path, type="jpeg", quality=96, animations="disabled")
    else:
        page.screenshot(path=path, animations="disabled")


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    with sync_playwright() as p:
        # The cached headless-shell has a broken V8 snapshot here; use full Chromium.
        chrome = os.path.expanduser("~/.cache/ms-playwright/chromium-1223/chrome-linux64/chrome")
        browser = p.chromium.launch(
            executable_path=chrome if os.path.exists(chrome) else None,
            args=["--force-color-profile=srgb", "--font-render-hinting=none"],
        )
        page = browser.new_page(viewport={"width": W, "height": H}, device_scale_factor=1)
        page.goto(HTML, wait_until="load")
        page.evaluate("() => document.fonts.ready")
        page.wait_for_timeout(300)

        if mode == "preview":
            out = os.path.join(HERE, "preview")
            os.makedirs(out, exist_ok=True)
            times = [float(x) for x in sys.argv[2:]] or [1.6, 4.9, 7.7, 10.7, 14.4]
            for t in times:
                snap(page, t, os.path.join(out, f"t{t:05.2f}.png"))
            print("preview:", ", ".join(f"{t:.2f}s" for t in times))
        elif mode == "full":
            frames = os.path.join(HERE, "frames")
            os.makedirs(frames, exist_ok=True)
            total = int(round(DUR * FPS))
            for i in range(total):
                snap(page, i / FPS, os.path.join(frames, f"{i:05d}.jpg"), jpeg=True)
                if i % 90 == 0:
                    print(f"frame {i}/{total}", flush=True)
            snap(page, 14.4, os.path.join(HERE, "poster.png"))
            print("frames done:", total)
        browser.close()

    if mode == "full":
        subprocess.run([sys.executable, os.path.join(HERE, "audio.py")], check=True)
        out = os.path.join(HERE, "opi-promo-9x16.mp4")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(FPS), "-i", os.path.join(HERE, "frames", "%05d.jpg"),
            "-i", os.path.join(HERE, "audio.wav"),
            "-c:v", "libx264", "-preset", "medium", "-crf", "17",
            "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.2",
            "-movflags", "+faststart",
            "-c:a", "aac", "-b:a", "192k", "-shortest", out,
        ], check=True)
        print("encoded:", out)


if __name__ == "__main__":
    main()
