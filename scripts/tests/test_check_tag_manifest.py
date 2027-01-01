#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check-tag-manifest.py"


class TagManifestTest(unittest.TestCase):
    def run_script(
        self,
        manifest: dict,
        assets: dict[str, bytes],
        existing: list[str] | None = None,
        existing_meta: str | None = None,
    ) -> subprocess.CompletedProcess:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            mf = root / "version.json"
            mf.write_text(json.dumps(manifest))
            adir = root / "assets"
            adir.mkdir()
            for name, data in assets.items():
                (adir / name).write_bytes(data)
            cmd = [sys.executable, str(SCRIPT), "--manifest", str(mf), "--assets", str(adir)]
            if existing is not None:
                ex = root / "existing.txt"
                ex.write_text("\n".join(existing) + "\n")
                cmd += ["--existing", str(ex)]
            if existing_meta is not None:
                exm = root / "existing.tsv"
                exm.write_text(existing_meta)
                cmd += ["--existing-meta", str(exm)]
            return subprocess.run(cmd, capture_output=True, text=True, check=False)

    def manifest(self, size: int | None, sha: str | None) -> dict:
        return {
            "packages": {
                "linux": {
                    "normal": {
                        "url": "https://opi.erik.xyz/download/v1/app.bin",
                        "size": size,
                        "sha256": sha,
                    }
                }
            }
        }

    def test_rejects_null_digest(self):
        res = self.run_script(self.manifest(3, None), {"app.bin": b"abc"})
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("sha256", res.stderr)

    def test_rejects_size_mismatch(self):
        res = self.run_script(self.manifest(4, "0" * 64), {"app.bin": b"abc"})
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("大小", res.stderr)

    def test_rejects_wrong_digest(self):
        res = self.run_script(self.manifest(3, "a" * 64), {"app.bin": b"abc"})
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("sha256", res.stderr)

    def test_accepts_matching_manifest(self):
        res = self.run_script(self.manifest(3, hashlib.sha256(b"abc").hexdigest()), {"app.bin": b"abc"})
        self.assertEqual(res.returncode, 0, res.stderr)

    def test_version_mismatch_is_rejected(self):
        manifest = self.manifest(3, hashlib.sha256(b"abc").hexdigest())
        manifest["version"] = "1.31.26"
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            mf = root / "version.json"
            mf.write_text(json.dumps(manifest))
            adir = root / "assets"
            adir.mkdir()
            (adir / "app.bin").write_bytes(b"abc")
            cmd = [
                sys.executable, str(SCRIPT), "--manifest", str(mf),
                "--assets", str(adir), "--version", "1.31.25",
            ]
            res = subprocess.run(cmd, capture_output=True, text=True, check=False)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("清单版本", res.stderr)
            ok = subprocess.run(cmd[:-1] + ["1.31.26"], capture_output=True, text=True, check=False)
            self.assertEqual(ok.returncode, 0, ok.stderr)

    def test_rejects_non_hex_digest(self):
        res = self.run_script(self.manifest(3, "z" * 64), {"app.bin": b"abc"})
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("sha256", res.stderr)

    def test_existing_release_asset_accepted_and_site_components_optional(self):
        manifest = self.manifest(3, hashlib.sha256(b"abc").hexdigest())
        manifest["components"] = {
            "dicts": {
                "url": "https://opi.erik.xyz/download/components/dicts/opi-dicts.zip",
                "size": 3,
                "sha256": "0" * 64,
            },
            "asr-engine-linux-x86_64": {
                "url": "https://opi.erik.xyz/download/components/asr/engine/opi-engine.zip",
                "size": 3,
                "sha256": "a" * 64,
            },
        }
        res = self.run_script(manifest, {}, existing=["app.bin", "opi-engine.zip"])
        self.assertEqual(res.returncode, 0, res.stderr)

    def test_existing_release_asset_digest_is_verified(self):
        digest = hashlib.sha256(b"abc").hexdigest()
        manifest = self.manifest(3, digest)
        ok = self.run_script(
            manifest, {}, existing=["app.bin"],
            existing_meta=f"app.bin\t3\tsha256:{digest}\n",
        )
        self.assertEqual(ok.returncode, 0, ok.stderr)
        bad = self.run_script(
            manifest, {}, existing=["app.bin"],
            existing_meta=f"app.bin\t3\tsha256:{'b' * 64}\n",
        )
        self.assertNotEqual(bad.returncode, 0)
        self.assertIn("现有资产 sha256", bad.stderr)
        missing = self.run_script(manifest, {}, existing=["app.bin"], existing_meta="app.bin\t3\t\n")
        self.assertNotEqual(missing.returncode, 0)
        self.assertIn("缺少 sha256 摘要", missing.stderr)
        wrong_size = self.run_script(
            manifest, {}, existing=["app.bin"],
            existing_meta=f"app.bin\t4\tsha256:{digest}\n",
        )
        self.assertNotEqual(wrong_size.returncode, 0)
        self.assertIn("现有资产大小", wrong_size.stderr)

    def test_checks_all_components(self):
        manifest = self.manifest(3, hashlib.sha256(b"abc").hexdigest())
        manifest["components"] = {
            "dicts": {
                "url": "https://opi.erik.xyz/download/components/dicts/opi-dicts.zip",
                "size": 3,
                "sha256": "0" * 64,
            }
        }
        res = self.run_script(manifest, {"app.bin": b"abc", "opi-dicts.zip": b"xyz"})
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("components.dicts", res.stderr)


if __name__ == "__main__":
    unittest.main()
