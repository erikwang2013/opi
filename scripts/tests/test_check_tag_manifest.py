#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 erik.xyz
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
    def run_script(self, manifest: dict, assets: dict[str, bytes]) -> subprocess.CompletedProcess:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            mf = root / "version.json"
            mf.write_text(json.dumps(manifest))
            adir = root / "assets"
            adir.mkdir()
            for name, data in assets.items():
                (adir / name).write_bytes(data)
            return subprocess.run(
                [sys.executable, str(SCRIPT), "--manifest", str(mf), "--assets", str(adir)],
                capture_output=True,
                text=True,
                check=False,
            )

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
