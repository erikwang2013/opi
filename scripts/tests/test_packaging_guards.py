#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 erik.xyz
# SPDX-License-Identifier: MIT

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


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
                    self.assertLess(entry["size"], 100_000_000, f"{platform}.{tier}")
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
        self.assertIn("*S-1-5-32-545:(RX,AD)", acl)
        self.assertIn("*S-1-3-0:(OI)(CI)F", acl)
        self.assertIn("hardened data dir (icacls=0)", acl)
        self.assertIn("DeleteCurrentUserInstallData", acl)
        self.assertIn("GetSHA256OfUnicodeString", acl)
        self.assertIn("MigrateLegacyUserData", acl)
        unins = self.read("scripts/windows/opi-code-uninstall.iss")
        self.assertIn("PurgeAllData := DeleteUserData", unins)
        iss = self.read("scripts/windows/opi.iss")
        self.assertIn('#include "opi-code-data.iss"', iss)
        self.assertIn("HardenUserDataDir()", iss)
        self.assertIn("RaiseException", iss)
        rust = self.read("crates/tsf-opi/src/dict_path.rs")
        self.assertIn("user_data_dir_name", rust)
        self.assertIn("legacy_install_data_root_from_dicts", rust)
        kotlin = self.read("desktop/src/main/kotlin/xyz/erik/opi/candidate/CustomPhraseStore.kt")
        self.assertIn("installUserKey", kotlin)
        self.assertIn("installDataBaseDirFor", kotlin)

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
