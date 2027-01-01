// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 开源致谢（2026-11-02 用户裁决「所有关于页面增加开源致谢」）。条目与 Android/
// 桌面/iOS/macOS 各端同一份；只列项目真的使用的上游，不确定的写「及相关贡献者」。
// 逐条数据许可见 `data/raw/LICENSES.md`。

export interface CreditSection {
  title: string;
  items: string[];
}

export const OPEN_SOURCE_CREDITS: CreditSection[] = [
  {
    title: 'Project',
    items: [
      'Opi (Open People Input) source code is open-sourced under the MIT license; dictionary data and visual assets are distributed under their respective licenses.',
    ],
  },
  {
    title: 'Rust and open-source crates',
    items: [
      'Rust language, standard library, and Cargo toolchain (The Rust Project and contributors)',
      'serde / serde_json (data serialization)',
      'memmap2 (memory-mapped dictionaries)',
      'jni (Android JNI bindings)',
      'snow / x25519-dalek (Noise protocol and key exchange)',
      'postcard / sha2 / hex / getrandom / socket2 (cross-device clipboard)',
      'thiserror (error handling)',
      'windows-rs (Windows TSF / IMM32 bindings)',
      'sherpa-rs (Rust bindings for sherpa-onnx)',
      'proptest / hound (testing and audio reading, dev only)',
      'and all transitive dependencies and contributors in Cargo.lock',
    ],
  },
  {
    title: 'Dictionaries and data sources',
    items: [
      'rime-ice (Ice Pinyin), rime-essay, rime-luna-pinyin, rime-pinyin-simp, rime-terra-pinyin, rime-stroke, rime-wubi, rime-cangjie',
      'chinese-xinhua (idioms and xiehouyu)',
      'THUOCL (Tsinghua Open Chinese Lexicon)',
      'Kangxi dictionary data (shunshi-kangxi-core, Shunshi.AI)',
      'OpenCC (Simplified/Traditional conversion), Unicode Unihan and the Unicode Character Database',
      'Google Books Ngram Frequency (English association source)',
      'Hundred Family Surnames (public domain) and project-curated tables',
      'and contributors; see data/raw/LICENSES.md for sources and licenses',
    ],
  },
  {
    title: 'Platforms and frameworks',
    items: [
      'Android: Kotlin, Jetpack Compose, AndroidX',
      'Apple: Swift, UIKit, InputMethodKit, AppKit',
      'HarmonyOS: ArkTS, ArkUI, HarmonyOS SDK',
      'Linux: fcitx5',
      'Windows: Text Services Framework (TSF), IMM32, Win32',
      'Desktop: Compose for Desktop, Skiko, JNA',
    ],
  },
  {
    title: 'Emoji and kaomoji',
    items: [
      'OpenMoji (CC BY-SA 4.0, OpenMoji Project and contributors)',
      'rime_kaomoji_dict (MIT, Copyright (c) 2023 aoguai)',
      'Unicode emoji data (Unicode Consortium)',
    ],
  },
  {
    title: 'Speech recognition',
    items: [
      'sherpa-onnx (k2-fsa project and contributors)',
      'SenseVoice (FunAudioLLM / Alibaba Tongyi Lab and contributors)',
      'Whisper (OpenAI and contributors)',
      'Silero VAD (Silero team and contributors)',
      'ONNX Runtime (Microsoft and contributors)',
    ],
  },
  {
    title: 'Cross-device transfer',
    items: [
      'LocalSend (interaction and protocol inspiration for cross-device transfer; LocalSend project and contributors)',
    ],
  },
  {
    title: 'Other',
    items: [
      'Thanks to all contributors who submit code, data, and issue reports on GitHub, crates.io, Maven Central, and other communities.',
    ],
  },
];
