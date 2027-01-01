// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 开源致谢（2026-11-02 用户裁决「所有关于页面增加开源致谢」）。
//!
//! 条目是**共用文案**：设置页 `AboutSection.kt` 与键盘 `ime/AboutPanel.kt` 都读这一份，
//! 改文案只改这里。只列项目真的使用的上游；不确定的写「及相关贡献者」。
//! 数据许可的逐条来源与上游 pin 在 `data/raw/LICENSES.md`，本文件不重复记许可证全文。

package xyz.erik.opi.settings

internal data class CreditSection(val title: String, val items: List<String>)

internal val OPEN_SOURCE_CREDITS: List<CreditSection> = listOf(
    CreditSection(
        "Project",
        listOf(
            "Opi (Open People Input) source code is open-sourced under the MIT license; dictionary data and visual assets are distributed under their respective licenses.",
        ),
    ),
    CreditSection(
        "Rust and open-source crates",
        listOf(
            "Rust language, standard library, and Cargo toolchain (The Rust Project and contributors)",
            "serde / serde_json (data serialization)",
            "memmap2 (memory-mapped dictionaries)",
            "jni (Android JNI bindings)",
            "snow / x25519-dalek (Noise protocol and key exchange)",
            "postcard / sha2 / hex / getrandom / socket2 (cross-device clipboard)",
            "thiserror (error handling)",
            "windows-rs (Windows TSF / IMM32 bindings)",
            "sherpa-rs (Rust bindings for sherpa-onnx)",
            "proptest / hound (testing and audio reading, dev only)",
            "and all transitive dependencies and contributors in Cargo.lock",
        ),
    ),
    CreditSection(
        "Dictionaries and data sources",
        listOf(
            "rime-ice (Ice Pinyin), rime-essay, rime-luna-pinyin, rime-pinyin-simp, rime-terra-pinyin, rime-stroke, rime-wubi, rime-cangjie",
            "chinese-xinhua (idioms and xiehouyu)",
            "THUOCL (Tsinghua Open Chinese Lexicon)",
            "Kangxi dictionary data (shunshi-kangxi-core, Shunshi.AI)",
            "OpenCC (Simplified/Traditional conversion), Unicode Unihan and the Unicode Character Database",
            "Google Books Ngram Frequency (English association source)",
            "Hundred Family Surnames (public domain) and project-curated tables",
            "and contributors; see data/raw/LICENSES.md for sources and licenses",
        ),
    ),
    CreditSection(
        "Platforms and frameworks",
        listOf(
            "Android: Kotlin, Jetpack Compose, AndroidX",
            "Apple: Swift, UIKit, InputMethodKit, AppKit",
            "HarmonyOS: ArkTS, ArkUI, HarmonyOS SDK",
            "Linux: fcitx5",
            "Windows: Text Services Framework (TSF), IMM32, Win32",
            "Desktop: Compose for Desktop, Skiko, JNA",
        ),
    ),
    CreditSection(
        "Emoji and kaomoji",
        listOf(
            "OpenMoji (CC BY-SA 4.0, OpenMoji Project and contributors)",
            "rime_kaomoji_dict (MIT, Copyright (c) 2023 aoguai)",
            "Unicode emoji data (Unicode Consortium)",
        ),
    ),
    CreditSection(
        "Speech recognition",
        listOf(
            "sherpa-onnx (k2-fsa project and contributors)",
            "SenseVoice (FunAudioLLM / Alibaba Tongyi Lab and contributors)",
            "Whisper (OpenAI and contributors)",
            "Silero VAD (Silero team and contributors)",
            "ONNX Runtime (Microsoft and contributors)",
        ),
    ),
    CreditSection(
        "Cross-device transfer",
        listOf(
            "LocalSend (interaction and protocol inspiration for cross-device transfer; LocalSend project and contributors)",
        ),
    ),
    CreditSection(
        "Other",
        listOf(
            "Thanks to all contributors who submit code, data, and issue reports on GitHub, crates.io, Maven Central, and other communities.",
        ),
    ),
)
