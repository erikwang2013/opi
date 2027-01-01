// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 词库装载（2026-10-21 从 `KeyboardViewController.swift` 搬出，本文件为压 500 行门禁）。
// 与 `OpiEngineSwitches.swift` 同思路：只搬家，不加行为。
//
// ⚠️ 本机无 Swift 编译器，只在 Apple CI 真编译。

import Foundation

/// 进程级成功标记（2026-10-26）：Rust 引擎是进程单例，每个新控制器实例都重装
/// 32MB luna + trad 会白付 139ms+；成功一次后直接复用。失败不置位，保留重试。
private var processDictionaryLoaded = false
/// 繁体库（可选增强）的进程级尝试标记（2026-11-02）：启动只为繁体装 32MB 不划算，
/// 首次进繁体模式时才读；成功/失败都置位（失败语义仍是「回退简体库」）。
private var processTradDictionaryTried = false

extension KeyboardViewController {

    /// 装载主词库。
    ///
    /// 词库文件来自**扩展自己的 bundle**（不是宿主 App、不是 App Group）——
    /// 与 Android 把 luna.opid / trad.opid 放进 assets 同一思路。
    /// 文件从哪来见 ios/README.md「构建集成」。
    func loadDictionaries() {
        if processDictionaryLoaded {
            dictionaryLoaded = true
            // 同进程的上一实例可能没碰过繁体；当前引擎仍是繁体态（进程单例）才补装。
            if engine.mode() == .traditional { ensureTradDictionaryLoaded() }
            return
        }
        if let p = Bundle.main.path(forResource: "luna", ofType: "opid") {
            dictionaryLoaded = engine.load(path: p)
        } else {
            // 没打包词库文件 → 退化用编译进二进制的内置回退词库
            // （opi_load 对空路径的语义）。可用但候选很少，UI 上要提示。
            dictionaryLoaded = engine.load(path: "")
        }
        // 繁体库可选且**懒装**（2026-11-02）：失败不是错误 —— 繁体模式回退简体库。
        // 只有引擎当前已是繁体态（上一实例留下的进程单例状态）才现在装。
        if engine.mode() == .traditional { ensureTradDictionaryLoaded() }
        if !dictionaryLoaded {
            // 不静默。候选栏里会显示「词库未装载」。
            NSLog("[OPI] dictionary load failed — engine will degrade to no-op")
        } else {
            processDictionaryLoaded = true
        }
    }

    /// 首次进繁体模式前补装 trad.opid（幂等；每进程只试一次）。
    /// 缺文件/装载失败都只降级：繁体模式查简体库（Rust 侧 `trad_dict == None` 的回退）。
    func ensureTradDictionaryLoaded() {
        guard !processTradDictionaryTried else { return }
        processTradDictionaryTried = true
        guard let t = Bundle.main.path(forResource: "trad", ofType: "opid") else { return }
        engine.loadTrad(path: t)
    }

    /// 可选增强词库：笔画与五笔。**懒加载**（2026-10-23）：只有用户选到对应输入模式
    /// 时才读（`applyInputMode` 调这里），启动不再无条件装这两张。
    ///
    /// 为什么值得懒：两张共约 8.6 MB，而 `load_mmap` 后 `validate()` 要**读完并校验
    /// 每个字节**才开用 —— 开机为没人用的方案付这笔读盘/常驻页不划算。
    /// 文件名与 Android `EngineLoader` 的常量**逐字对齐**
    /// （`ASSET_NAME_STROKE` = `stroke.opid`、`ASSET_NAME_WUBI86` = `wubi86.opid`）。
    /// `scripts/apple/package-ios.sh` 会把它们从 `android/app/src/main/assets/`
    /// 拷进 appex 根目录（`Bundle.main` 就是扩展自己）。用 Xcode 集成时要手工加进
    /// 扩展 target 的 Copy Bundle Resources，**文件名一个字都别改**。
    ///
    /// 三条失败语义与 Android `EngineLoader.loadStrokeAsset/loadWubiAsset` 相同：
    /// 缺文件 / 装载返回 false → **只降级**（那一个方案回退普通路径），不动 luna 与 trad。
    func loadBundledDictionary(for mode: InputMode) {
        switch mode {
        case .stroke: loadStrokeDictionaryIfNeeded()
        case .wubi: loadWubiDictionaryIfNeeded()
        default: break
        }
    }

    /// 幂等：`Tried` 在**尝试前**置位 —— 失败也不重试，切模式不反复读文件、
    /// 失败日志只打一次（失败语义本身不改：只降级）。
    private func loadStrokeDictionaryIfNeeded() {
        guard !strokeDictionaryTried else { return }
        strokeDictionaryTried = true
        if let p = Bundle.main.path(forResource: "stroke", ofType: "opid") {
            if !engine.loadStroke(path: p) {
                NSLog("[OPI] failed to load stroke.opid — stroke keyboard falls back to plain path (no candidates)")
            }
        } else {
            NSLog("[OPI] stroke.opid missing from bundle — stroke keyboard has no candidates (see ios/README.md)")
        }
    }

    private func loadWubiDictionaryIfNeeded() {
        guard !wubiDictionaryTried else { return }
        wubiDictionaryTried = true
        // 五笔码表：**只装一张**（86/98 的码空间重叠、权重不可比，两张同时进引擎 =
        // 两套体系打架；Android `EngineLoader` 与 fcitx5 的 `opi_wubi.h` 同一条裁决）。
        // `package-ios.sh` 只拷 86，本端也没有「选 86/98」的设置项（设置面板里没有，
        // 因为 98 的码表没进 bundle）⇒ 恒装 86（Android 缺省也是 86）。
        if let p = Bundle.main.path(forResource: "wubi86", ofType: "opid") {
            if !engine.loadWubi(path: p) {
                NSLog("[OPI] failed to load wubi86.opid — Wubi falls back to plain path (no candidates)")
            }
        } else {
            NSLog("[OPI] wubi86.opid missing from bundle — Wubi has no candidates (see ios/README.md)")
        }
        // ⚠️ 装完**不换方案**（`opi_load_wubi` / `opi_load_stroke` 的契约：装载只管码表）：
        // 要用它们得用户从输入模式菜单选「五笔」/「笔画键盘」——那时 `applyInputMode`
        // 才会 `setScheme`。所以「装了没换成方案」不是 bug，是这两条出口的分工。
    }
}
