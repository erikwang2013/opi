**[English](README.en.md) · [中文](README.md)**

# Open People Input (OPI)

Chinese name **小欧** (also the project pet), English name **opi**. A multi-platform input method that goes back to the basics.

> **Website**: [opi.erik.xyz](https://opi.erik.xyz) · **Downloads**: [GitHub Releases](https://github.com/erikwang2013/opi/releases) · **Install guides**: [docs/install/](docs/install/README.md)

[![OPI website](docs/site-preview.png)](https://opi.erik.xyz)

## Download & install

| Platform | Artifact | Install |
|---|---|---|
| Android | APK (full / normal / basic) | [Android guide](docs/install/android.md) |
| Windows | EXE (full / normal / basic, unsigned) | [Windows guide](docs/install/windows.md) |
| Linux | DEB / RPM (full / normal / basic) | [Linux guide](docs/install/linux.md) |
| Linux (Nix / NixOS) | Nix offline binary-cache bundle / Nix flake (fcitx5 addon + desktop app) | [Nix guide](docs/install/nix.md) |
| macOS | PKG (beta, unsigned) | [macOS](docs/install/macos.md) |
| iOS | IPA (beta, unsigned) | [iOS](docs/install/ios.md) |
| HarmonyOS | HAP (beta, unsigned) | [HarmonyOS](docs/install/harmony.md) |

Three package tiers:

- **Full / Normal**: all dictionaries included; on Android / Windows / Linux desktop the speech engine and models download on demand (the 615MB models are no longer bundled; installers stay under 100 MB; Full remains as a compatibility tier serving the same lightweight artifact). On macOS and HarmonyOS the engine is bundled while models download on demand; iOS uses system on-device speech.
- **Basic**: app code plus the core pinyin dictionary; on Android / Windows / Linux desktop the speech engine, models and extended dictionaries download in Settings.

On Linux, add OPI to the fcitx5 input-method group after installing; see [Linux guide §4](docs/install/linux.md). On NixOS, enable the `programs.opi.enable = true` module; see [Nix guide](docs/install/nix.md).

## Highlights

- **One engine, six native clients**: Android, Windows, Linux, iOS, macOS, HarmonyOS.
- **Local first**: input, clipboard and speech stay on-device by default; no account, ads or telemetry.
- **Auditable privacy**: open dependencies and source; the About page opens the privacy policy in-app (bundled offline on Android and desktop).
- **Built-in dictionaries**: Pinyin, Traditional, Wubi, stroke, rare characters, high-frequency words and associations; nationwide five-level place names (province/city/district/town/village), natural geography, scenic spots and historical aliases; idioms, xiehouyu, proverbs and sayings, internet slang, Henan dialect and Kangxi dictionary word combinations; legend, common personal-name, film/TV, historical/modern figure, entertainment, sports-event and game names; Simplified phrases get Traditional counterparts, plus Traditional-only idioms; the main dictionary uses a v2 source-token composition format and stroke/Wubi tables use a v3 offset-free compact format (English table compressed the same way), all offline.
- **Cross-device transfer**: LAN discovery and encrypted sessions for files, folders, photos, text and clipboard; new devices require both sides to confirm the same 6-digit code, paired devices reconnect automatically, file transfer is capped at 2 GiB/s, and a “default receive” switch is available in Settings; choose the peer when several devices are online.
- **Smart association**: after committing a word, offers semantic continuations (off by default, enable in Settings); the association table is filtered by word boundaries and longest-match tokens to reject cross-word fragments and numeric noise, with chained continuations.
- **Wubi**: each key on the 26-key keyboard shows its roots (up to 4); long-pressing a letter key lets you pick any root on that key and feeds it into code composition (never directly to the text field), and pure-Wubi input previews the chosen root combination (Android / iOS / HarmonyOS).
- **On-device speech**: SenseVoice / Whisper recognition; audio is neither persisted nor uploaded; on Android / Windows / Linux desktop both the speech engine and models are downloaded on demand after install/upgrade; macOS / HarmonyOS bundle the engine with models on demand; iOS uses system on-device speech.
- **Local data**: on Windows, the user-private `%LOCALAPPDATA%\opi` directory keeps settings, custom phrases and learned word frequencies (per-user OS ACL; survives upgrades; the uninstaller asks whether to keep it; legacy data under `<install>\data` is read automatically on first run). The speech engine and models live in `%LOCALAPPDATA%\opi\models` and also survive upgrades.
- **Opi the pet, twelve moods**: input state drives Opi's expressions; mobile keyboards also cycle twelve moods — smiling, cheerful, crying, downcast, terrified, angry, coquettish, cute, pleasing, knocking, face-palm and tongue-out.
- **Measured performance**: engine hot paths, first frame and candidate fetch have budgets and tests; see [performance notes](docs/performance.md).

## Verification boundary

What has been verified on each platform, and what still needs a real device, is recorded per chapter in [docs/install/README.md](docs/install/README.md). iOS / macOS / HarmonyOS are currently buildable beta artifacts; signing and real-device runs still need your own verification.

## Development

```bash
cargo test --locked -p engine-core -p engine-data -p opi-clip
./desktop/gradlew -p desktop test
./android/gradlew -p android testDebugUnitTest
```

Toolchains, packaging and per-platform build steps are in [docs/install/](docs/install/README.md); the website source, promo materials, and development docs live on the `dev` branch.

## Licence

- **Code**: MIT, see [`LICENSE`](LICENSE).
- **Dictionary data**: licensed separately; per-item sources and licences are in [`data/raw/LICENSES.md`](data/raw/LICENSES.md).
- **Visual assets**: the Opi character, stickers, icons and documentation artwork are proprietary; commercial use requires written permission. See [`ASSETS-LICENSE.md`](ASSETS-LICENSE.md).

<!-- assets-license:start -->
## Visual Assets License

The Opi character, its stickers, sticker tables, app icons and documentation artwork are **proprietary assets, not open source**: commercial use requires written authorization; personal non-commercial use of unmodified official releases is allowed. Code stays MIT; OpenMoji (CC BY-SA 4.0) and kaomoji (MIT) keep their upstream licences. See [ASSETS-LICENSE.md](ASSETS-LICENSE.md).
<!-- assets-license:end -->
