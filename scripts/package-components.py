#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
"""三档打包的组件准备（2026-11-01）。

产出（与 site/version.json 的 components 布局一致）：
  <out>/asr-bundle/asr/{sensevoice,whisper-small.en,vad}/...  站点按需模型源（不再随完整包内置）
  <out>/dicts/opi-dicts.zip                                  基础包设置页下载（含拼音主词库）
  <out>/asr/opi-asr-models.zip                               所有档位按需下载的语音模型
  （asr-engine/*.zip 由各平台构建任务单独产出，不在本脚本内。）

模型不进 git；源目录由 --models 指到本机已下载的模型根（含 sensevoice、
whisper-small.en、vad 三个子目录与各自的 manifest.json）。本脚本只搬运与打包，
不联网、不改模型。字典包直接取 Android 分发副本。
"""
import argparse
import hashlib
import json
import os
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# 基础包含 app 代码与拼音主词库 luna.opid；扩展词库（繁体/笔画/五笔等）在此按需下载。
DICT_FILES = ["luna.opid", "trad.opid", "stroke.opid", "wubi86.opid", "wubi98.opid",
              "rare_index.tsv", "kangxi.tsv"]
MODEL_PACKS = ["sensevoice", "whisper-small.en", "vad"]
LICENSE = """# 语音模型许可与署名

本目录的模型由各端设置页（或首次启动/升级提示）按需下载；2027-01-01 起不再随“完整包”内置。

- SenseVoiceSmall（sherpa-onnx 转换版）：FunASR Model Open Source License v1.1，
  上游 https://github.com/FunAudioLLM/SenseVoice 与
  https://huggingface.co/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17
- Whisper small.en（int8 ONNX，sherpa-onnx 转换版）：OpenAI Whisper 权重 MIT，
  https://huggingface.co/csukuangfj/sherpa-onnx-whisper-small.en
- Silero VAD：MIT，https://github.com/snakers4/silero-vad
- sherpa-onnx 运行时：Apache-2.0，https://github.com/k2-fsa/sherpa-onnx

模型文件由下载器逐文件 SHA-256 校验；本目录另附 manifest.json（Rust 加载器读取）。
"""


def copy_file(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists():
        dst.unlink()
    try:
        os.link(src, dst)
    except OSError:
        shutil.copy2(src, dst)


def stage_models(models: Path, out: Path) -> None:
    root = out / "asr-bundle" / "asr"
    # 清空旧暂存，避免上一次构建残留的文件被打进模型包。
    if root.exists():
        shutil.rmtree(root)
    for pack in MODEL_PACKS:
        src = models / pack
        if src.is_dir() and src.is_symlink():
            raise SystemExit(f"模型目录不能是符号链接：{src}")
        if not src.is_dir():
            raise SystemExit(f"缺少模型目录：{src}")
        manifest = src / "manifest.json"
        if not manifest.is_file() or manifest.is_symlink():
            raise SystemExit(f"缺少模型清单：{manifest}")
        try:
            listed = json.loads(manifest.read_text(encoding="utf-8")).get("files", [])
        except (OSError, json.JSONDecodeError) as exc:
            raise SystemExit(f"模型清单损坏 {manifest}：{exc}") from exc
        for item in listed:
            rel = item.get("path") if isinstance(item, dict) else None
            if not isinstance(rel, str) or not rel or rel.startswith("/") or ".." in Path(rel).parts:
                raise SystemExit(f"模型清单路径不安全 {manifest}: {rel!r}")
            f = src / rel
            if f.is_symlink() or not f.is_file():
                raise SystemExit(f"模型文件缺失或为符号链接：{f}")
            if isinstance(item.get("size"), int) and f.stat().st_size != item["size"]:
                raise SystemExit(f"模型大小不符 {f}：{f.stat().st_size} ≠ {item['size']}")
            if isinstance(item.get("sha256"), str) and len(item["sha256"]) == 64:
                got = sha256_file(f)
                if got != item["sha256"].lower():
                    raise SystemExit(f"模型 SHA-256 不符 {f}：{got} ≠ {item['sha256']}")
        for f in src.iterdir():
            if f.is_symlink():
                raise SystemExit(f"模型目录不能含符号链接：{f}")
            if f.is_file() and not f.name.endswith(".aria2"):
                copy_file(f, root / pack / f.name)
    (root / "LICENSES.md").write_text(LICENSE, encoding="utf-8")


def build_dict_zip(out: Path, _version: str) -> Path:
    assets = ROOT / "android" / "app" / "src" / "main" / "assets"
    # 站点布局是 <out>/dicts/opi-dicts.zip（out = components 根目录）。
    dst = out / "dicts" / "opi-dicts.zip"
    dst.parent.mkdir(parents=True, exist_ok=True)
    # 固定时间戳：包内 DictPack.BYTES/SHA256 是写死的，zip 必须在任意机器上可复现。
    with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in DICT_FILES:
            src = assets / name
            if not src.is_file():
                raise SystemExit(f"缺少词库文件：{src}")
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, src.read_bytes(), compresslevel=9)
    return dst


def build_asr_zip(out: Path) -> Path:
    root = out / "asr-bundle" / "asr"
    dst = out / "asr" / "opi-asr-models.zip"
    dst.parent.mkdir(parents=True, exist_ok=True)
    # 固定时间戳/属性/顺序：与 dict zip 一样可复现，version.json 摘要不会漂。
    with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in sorted(root.rglob("*")):
            if not path.is_file() or path.is_symlink():
                continue
            info = zipfile.ZipInfo("asr/" + path.relative_to(root).as_posix(), date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, path.read_bytes(), compresslevel=9)
    return dst


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def sha256(path: Path) -> str:
    return sha256_file(path)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", type=Path)
    ap.add_argument("--dicts-only", action="store_true",
                    help="只构建词库 zip（供发布流水线作为 GitHub Release 兜底资产）")
    ap.add_argument("--out", type=Path, default=ROOT / "dist" / "components")
    ap.add_argument("--version", default=(ROOT / "site" / "version.json").exists()
                    and json.loads((ROOT / "site" / "version.json").read_text())["version"]
                    or "0.0.0")
    args = ap.parse_args()
    out = args.out
    z = build_dict_zip(out, args.version)
    if args.dicts_only:
        info = {
            "version": args.version,
            "dicts": {"name": z.name, "size": z.stat().st_size, "sha256": sha256(z)},
        }
        print(json.dumps(info, ensure_ascii=False, indent=2))
        return
    if args.models is None:
        ap.error("--models is required unless --dicts-only is given")
    stage_models(args.models, out)
    asr_zip = build_asr_zip(out)
    info = {
        "version": args.version,
        "dicts": {"name": z.name, "size": z.stat().st_size, "sha256": sha256(z)},
        "asr": {
            "name": asr_zip.name,
            "size": asr_zip.stat().st_size,
            "sha256": sha256(asr_zip),
        },
    }
    print(json.dumps(info, ensure_ascii=False, indent=2))
    print(f"模型目录：{(out / 'asr-bundle' / 'asr')}")


if __name__ == "__main__":
    main()
