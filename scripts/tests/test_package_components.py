#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 erik.xyz
# SPDX-License-Identifier: MIT

import importlib.util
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
            self.assertEqual(names, {"asr/LICENSES.md", "asr/sensevoice/model.onnx"})


if __name__ == "__main__":
    unittest.main()
