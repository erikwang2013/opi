// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 开源致谢（2026-11-02 用户裁决「所有关于页面增加开源致谢」）。条目与 Android/
// 桌面/iOS/鸿蒙各端同一份；只列项目真的使用的上游，不确定的写「及相关贡献者」。
// 逐条数据许可见 `data/raw/LICENSES.md`。

import Foundation

enum OpiCredits {
    struct Section {
        let title: String
        let items: [String]
    }

    static let sections: [Section] = [
        Section(
            title: "Project",
            items: [
                "The Opi input method (opi) source code is open source under the MIT license; dictionary data and visual assets are licensed separately.",
            ]
        ),
        Section(
            title: "Rust and open-source crates",
            items: [
                "The Rust language, standard library and Cargo toolchain (The Rust Project and contributors)",
                "serde / serde_json (data serialization)",
                "memmap2 (memory-mapped dictionaries)",
                "jni (Android JNI bindings)",
                "snow / x25519-dalek (Noise protocol and key exchange)",
                "postcard / sha2 / hex / getrandom / socket2 (cross-device clipboard)",
                "thiserror (error handling)",
                "windows-rs (Windows TSF / IMM32 bindings)",
                "sherpa-rs (Rust bindings for sherpa-onnx)",
                "proptest / hound (testing and audio reading; development only)",
                "and all transitive dependencies and contributors in Cargo.lock",
            ]
        ),
        Section(
            title: "Dictionaries and data sources",
            items: [
                "rime-ice (Ice Pinyin), rime-essay, rime-luna-pinyin, rime-pinyin-simp, rime-terra-pinyin, rime-stroke, rime-wubi, rime-cangjie",
                "chinese-xinhua (idioms and xiehouyu)",
                "THUOCL (Tsinghua Open Chinese Lexicon)",
                "Kangxi dictionary data (shunshi-kangxi-core, Shunshi.AI)",
                "OpenCC (Simplified/Traditional conversion), Unicode Unihan and the Unicode Character Database",
                "Google Books Ngram Frequency (English association word source)",
                "Hundred Family Surnames (public domain) and manually curated project tables",
                "and contributors; see data/raw/LICENSES.md for per-source details and licenses",
            ]
        ),
        Section(
            title: "Platforms and frameworks",
            items: [
                "Android: Kotlin, Jetpack Compose, AndroidX",
                "Apple: Swift, UIKit, InputMethodKit, AppKit",
                "HarmonyOS: ArkTS, ArkUI, HarmonyOS SDK",
                "Linux: fcitx5",
                "Windows: Text Services Framework (TSF), IMM32, Win32",
                "Desktop: Compose for Desktop, Skiko, JNA",
            ]
        ),
        Section(
            title: "Emoji and kaomoji",
            items: [
                "OpenMoji (CC BY-SA 4.0, OpenMoji Project and contributors)",
                "rime_kaomoji_dict (MIT, Copyright (c) 2023 aoguai)",
                "Unicode emoji data (Unicode Consortium)",
            ]
        ),
        Section(
            title: "Speech recognition",
            items: [
                "sherpa-onnx (k2-fsa project and contributors)",
                "SenseVoice (FunAudioLLM / Alibaba Tongyi Lab and contributors)",
                "Whisper (OpenAI and contributors)",
                "Silero VAD (Silero team and contributors)",
                "ONNX Runtime (Microsoft and contributors)",
            ]
        ),
        Section(
            title: "Cross-device transfer",
            items: [
                "LocalSend (interaction and protocol inspiration for cross-device transfer; LocalSend project and contributors)",
            ]
        ),
        Section(
            title: "Other",
            items: [
                "Thanks to all contributors who submit code, data, and issue reports on GitHub, crates.io, Maven Central, and other communities.",
            ]
        ),
    ]
}
