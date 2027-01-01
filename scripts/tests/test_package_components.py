#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

import importlib.util
import re
import tempfile
import unittest
import zipfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "package-components.py"
spec = importlib.util.spec_from_file_location("package_components", SCRIPT)
pc = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(pc)


class PackageComponentsTest(unittest.TestCase):
    def test_dict_zip_matches_client_constants(self):
        with tempfile.TemporaryDirectory() as tmp:
            z = pc.build_dict_zip(Path(tmp), "test")
            data = z.read_bytes()
            size, sha = len(data), pc.sha256(z)
        for rel in (
            "android/app/src/main/kotlin/xyz/erik/opi/settings/DictPack.kt",
            "desktop/src/main/kotlin/xyz/erik/opi/candidate/DictPack.kt",
        ):
            text = (pc.ROOT / rel).read_text(encoding="utf-8")
            m = re.search(r"const val BYTES = ([\d_]+)L", text)
            self.assertEqual(int(m.group(1).replace("_", "")), size, rel)
            m = re.search(r'const val SHA256 = "([0-9a-f]{64})"', text)
            self.assertEqual(m.group(1), sha, rel)

    def test_asr_models_zip_matches_site_layout(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            root = out / "asr-bundle" / "asr"
            (root / "sensevoice").mkdir(parents=True)
            (root / "LICENSES.md").write_text("lic", encoding="utf-8")
            (root / "sensevoice" / "model.onnx").write_bytes(b"model")
            z = pc.build_asr_zip(out)
            self.assertEqual(z, out / "asr" / "opi-asr-models.zip")
            with zipfile.ZipFile(z) as zf:
                names = set(zf.namelist())
                first = z.read_bytes()
            self.assertEqual(names, {"asr/LICENSES.md", "asr/sensevoice/model.onnx"})
            z2 = pc.build_asr_zip(out)
            self.assertEqual(first, z2.read_bytes(), "ASR zip must be reproducible")


if __name__ == "__main__":
    unittest.main()
