#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

import os
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = Path(__file__).resolve().parents[1]


class PackagingGuardTest(unittest.TestCase):
    def read(self, rel: str) -> str:
        return (ROOT / rel).read_text(encoding="utf-8")

    def test_android_packages_no_models_and_three_abis(self):
        g = self.read("android/app/build.gradle.kts")
        self.assertNotIn("assets/asr", g)
        self.assertNotIn("asrBundleDir", g)
        self.assertNotIn("ASR_MODELS_BUNDLED", g)
        self.assertIn('abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")', g)

    def test_tier_size_guards_use_same_decimal_limit(self):
        for rel in [
            ".github/workflows/android-release.yml",
            ".github/workflows/packages.yml",
            ".github/workflows/windows.yml",
            ".github/workflows/harmony.yml",
            ".github/workflows/apple.yml",
        ]:
            text = self.read(rel)
            self.assertNotIn("104857600", text, rel)
            self.assertNotIn("100MB", text.replace("超过 100MB", "").replace("exceeds 100MB", ""), rel)
            self.assertIn("100000000", text, f"{rel} missing 100000000-byte size guard")

    def test_windows_forbids_all_four_engine_dlls(self):
        text = self.read(".github/workflows/windows.yml")
        for dll in ["opi_asr.dll", "sherpa-onnx-c-api.dll", "sherpa-onnx-cxx-api.dll", "onnxruntime.dll"]:
            self.assertIn(dll, text)

    def test_site_full_manifest_points_to_lightweight_assets(self):
        import json
        if not (ROOT / "site/version.json").is_file():
            self.skipTest("main 发布树不带 site/（站点真源在 dev）")
        v = json.loads(self.read("site/version.json"))
        for platform, tiers in v["packages"].items():
            for tier, entry in tiers.items():
                if entry["size"] is not None:
                    # Nix 离线包是含 fcitx5/JRE/X11 运行时的完整闭包，不按安装包 100MB 门禁。
                    limit = 300_000_000 if platform.startswith("nix-") else 100_000_000
                    self.assertLess(entry["size"], limit, f"{platform}.{tier}")
                self.assertNotIn("-full", entry["url"], f"{platform}.{tier}")
            if "full" in tiers and "normal" in tiers:
                self.assertEqual(tiers["full"], tiers["normal"], platform)

    def test_packages_size_guard_covers_normal_and_full(self):
        text = self.read(".github/workflows/packages.yml")
        self.assertNotIn("if: env.TIER != 'normal'", text)
        self.assertIn("按档位重命名产物并检查体积", text)
        self.assertIn('TIER" = basic', text)

    def test_attach_release_drops_full_alias_and_ships_dicts(self):
        text = self.read(".github/workflows/attach-release.yml")
        self.assertNotIn("opi-$V-android-universal-full.apk", text)
        self.assertIn("opi-dicts.zip", text)
        self.assertIn("package-components.py --dicts-only", text)
        self.assertIn("seen_names", text)
        # main 不带 site/：清单从 dev 读取并核对版本。
        self.assertIn("default: 'dev'", text)
        self.assertIn("site/version.json?ref=$MANIFEST_REF", text)
        self.assertIn("--version \"$V\"", text)
        pkg = self.read(".github/workflows/packages.yml")
        self.assertIn("site/version.json?ref=$MANIFEST_REF", pkg)
        self.assertIn("manifest_ref", pkg)

    def test_dict_fallbacks_use_real_release_asset(self):
        for rel in [
            "android/app/src/main/kotlin/xyz/erik/opi/settings/DictPack.kt",
            "desktop/src/main/kotlin/xyz/erik/opi/candidate/DictPack.kt",
        ]:
            text = self.read(rel)
            self.assertIn("opi-dicts.zip", text)
            self.assertNotIn("opi-dicts-${", text)
            self.assertNotIn("opi-dicts-$OPI_VERSION", text)

    def test_windows_data_dir_is_per_user_and_acl_hardened(self):
        acl = self.read("scripts/windows/opi-code-data.iss")
        self.assertIn("/inheritance:r", acl)
        # Users 只读：不得再授予创建子目录（AD），否则可抢先创建别人的 u-<hash>。
        self.assertIn("*S-1-5-32-545:(RX)", acl)
        self.assertNotIn("(RX,AD)", acl)
        self.assertNotIn("MigrateLegacyUserData", acl)
        self.assertIn("hardened data dir (icacls=0)", acl)
        self.assertIn("DeleteCurrentUserInstallData", acl)
        self.assertIn("GetSHA256OfUnicodeString", acl)
        unins = self.read("scripts/windows/opi-code-uninstall.iss")
        self.assertIn("PurgeAllData := DeleteUserData", unins)
        iss = self.read("scripts/windows/opi.iss")
        self.assertIn('#include "opi-code-data.iss"', iss)
        self.assertIn("HardenUserDataDir()", iss)
        self.assertIn("RaiseException", iss)
        rust = self.read("crates/tsf-opi/src/dict_path.rs")
        self.assertIn("user_data_dir_name", rust)
        self.assertIn("legacy_install_data_root_from_dicts", rust)
        self.assertIn("legacy_install_user_data_root_from_dicts", rust)
        # 新写入根是用户私有的 LOCALAPPDATA\opi（旧安装目录只作只读回退）。
        self.assertIn('join("opi")', rust)
        kotlin = self.read("desktop/src/main/kotlin/xyz/erik/opi/candidate/CustomPhraseStore.kt")
        self.assertIn("installUserKey", kotlin)
        self.assertIn("installDataBaseDirFor", kotlin)
        self.assertIn("legacyInstallUserDataDirFor", kotlin)
        self.assertNotIn("installDataDir = installDataDirFor", kotlin)

    def test_site_download_has_no_duplicate_full_card(self):
        if not (ROOT / "site/index.html").is_file():
            self.skipTest("main 发布树不带 site/（站点真源在 dev）")
        zh = self.read("site/index.html")
        en = self.read("site/en/index.html")
        self.assertNotIn('<span class="os-name">完整包</span>', zh)
        self.assertNotIn('<span class="os-name">Full</span>', en)
        self.assertIn("普通 / 基础", zh)
        self.assertIn("Normal / Basic", en)

    def test_harmony_workflow_is_manual_only(self):
        wf = self.read(".github/workflows/harmony.yml")
        self.assertNotIn("\n  push:", wf.split("workflow_dispatch:", 1)[0])
        self.assertIn("workflow_dispatch:", wf)

    def test_update_ui_dedupes_identical_full_and_normal(self):
        for rel in [
            "android/app/src/main/kotlin/xyz/erik/opi/settings/UpdateDownloadUi.kt",
            "desktop/src/main/kotlin/xyz/erik/opi/candidate/UpdateDownloadUi.kt",
        ]:
            self.assertIn("distinctFull(", self.read(rel), rel)

    def test_tag_manifest_verifies_existing_release_digests(self):
        wf = self.read(".github/workflows/attach-release.yml")
        self.assertIn("--existing-meta", wf)
        self.assertIn(".digest", wf)
        checker = self.read("scripts/check-tag-manifest.py")
        self.assertIn("Release 现有资产 sha256", checker)
        self.assertIn("无法校验", checker)

    def test_harmony_prep_never_stages_models(self):
        s = self.read("scripts/prepare_harmony_asr.sh")
        self.assertIn('rm -rf "$RAW"', s)
        self.assertNotIn("OPI_SHERPA_OHOS_DIR", s)
        self.assertIn("sha256sum -c -", s)

    def test_nix_gradle_artifacts_manifest_is_safe(self):
        import json
        items = json.loads(self.read("nix/gradle-artifacts.json"))
        self.assertGreater(len(items), 0)
        seen = set()
        for it in items:
            path = it["path"]
            self.assertTrue(path.startswith(("org/", "com/", "net/", "javax/", "androidx/", "junit/")), path)
            self.assertNotIn("..", Path(path).parts, path)
            self.assertNotIn(path, seen, f"duplicate artifact path: {path}")
            seen.add(path)
            self.assertIn(it["repo"], ("google", "gradle-plugin"), path)
            self.assertRegex(it["hash"], r"^sha256-[A-Za-z0-9+/]{43}=$", path)


class DictManifestGuardTest(unittest.TestCase):
    def read(self, rel: str) -> str:
        return (ROOT / rel).read_text(encoding="utf-8")

    def test_site_manifest_and_mirror_match_client_constants(self):
        import hashlib
        import json
        if not (ROOT / "site/version.json").is_file():
            self.skipTest("main 发布树不带 site/（站点真源在 dev）")
        manifest = json.loads((ROOT / "site/version.json").read_text(encoding="utf-8"))
        entry = manifest["components"]["dicts"]
        for rel in (
            "android/app/src/main/kotlin/xyz/erik/opi/settings/DictPack.kt",
            "desktop/src/main/kotlin/xyz/erik/opi/candidate/DictPack.kt",
        ):
            text = (ROOT / rel).read_text(encoding="utf-8")
            m = re.search(r"const val BYTES = ([\d_]+)L", text)
            self.assertEqual(int(m.group(1).replace("_", "")), entry["size"], rel)
            m = re.search(r'const val SHA256 = "([0-9a-f]{64})"', text)
            self.assertEqual(m.group(1), entry["sha256"], rel)
        mirror = ROOT / "site/download/components/dicts/opi-dicts.zip"
        if mirror.is_file():
            data = mirror.read_bytes()
            self.assertEqual(len(data), entry["size"], "站点词库镜像大小与 version.json 不一致")
            self.assertEqual(hashlib.sha256(data).hexdigest(), entry["sha256"],
                             "站点词库镜像 sha256 与 version.json 不一致")

    def test_nfpm_uses_top_level_xz_compression(self):
        text = self.read("scripts/nfpm.yaml")
        self.assertIn("\ndeb:\n  compression: xz\n", text)
        self.assertIn("\nrpm:\n  compression: xz\n", text)
        overrides = text.split("overrides:", 1)[1].split("\n# 2027", 1)[0]
        self.assertNotIn("compression:", overrides)

    def test_trad_idioms_layer_is_present(self):
        rows = [
            line for line in self.read("data/raw/trad_idioms.tsv").splitlines() if line.strip()
        ]
        self.assertEqual(len(rows), 135)
        for row in rows:
            cols = row.split("\t")
            self.assertEqual(len(cols), 3, row)
            self.assertGreaterEqual(int(cols[2]), 2_000_001, row)


class TradFromSimpGateTest(unittest.TestCase):
    def test_trad_from_simp_rows_derive_from_luna(self):
        sys.path.insert(0, str(SCRIPTS))
        from merge_luna_kangxi import read_opid
        luna = ROOT / "android/app/src/main/assets/luna.opid"
        derived = ROOT / "data/raw/trad_from_simp.tsv"
        luna_pinyins = {py for w, py, _ in read_opid(luna) if len(w) >= 2}
        seen = set()
        count = 0
        prev = None
        for line in derived.read_text(encoding="utf-8").splitlines():
            cols = line.split("\t")
            self.assertEqual(len(cols), 3, line[:80])
            word, py, freq_s = cols
            self.assertTrue(2 <= len(word) <= 64 and not any(c.isspace() for c in word))
            self.assertIn(py, luna_pinyins, f"{word} 的拼音 {py} 不是 luna 词组拼音")
            key = (word, py)
            self.assertNotIn(key, seen, f"重复派生条目 {key}")
            seen.add(key)
            freq = int(freq_s)
            if prev is not None:
                self.assertLess(freq, prev, "词频必须严格递减")
            prev = freq
            count += 1
        self.assertGreater(count, 1_000_000, "trad_from_simp.tsv 规模异常")

    def test_trad_from_simp_check_mode_when_opencc_available(self):
        opencc = os.environ.get("OPENCC_BIN", "opencc")
        if not shutil.which(opencc):
            self.skipTest("OpenCC CLI 不在此机器 PATH（可用 OPENCC_BIN 指定）")
        proc = subprocess.run(
            [sys.executable, str(SCRIPTS / "gen_trad_from_simp.py"), "--check", "--opencc", opencc],
            cwd=ROOT,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr or proc.stdout)


class AssetCopyGuardTest(unittest.TestCase):
    def test_duplicated_assets_stay_identical(self):
        pairs = [
            ("android/app/src/main/assets/trad.opid", "data/generated/trad.opid"),
            ("android/app/src/main/assets/wubi86.opid", "data/generated/wubi86.opid"),
            ("android/app/src/main/assets/wubi98.opid", "data/generated/wubi98.opid"),
            ("data/raw/kangxi.tsv", "crates/fcitx5-opi/data/kangxi.tsv"),
            ("crates/fcitx5-opi/data/symbol_categories.tsv", "android/app/src/main/assets/symbol_categories.tsv"),
        ]
        for a, b in pairs:
            pa, pb = ROOT / a, ROOT / b
            if not pa.is_file() or not pb.is_file():
                continue
            self.assertEqual(pa.read_bytes(), pb.read_bytes(), f"{a} != {b}")


if __name__ == "__main__":
    unittest.main()
