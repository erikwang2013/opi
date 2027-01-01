// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · **CI 已真编译**（apple.yml 的 iOS job，2026-10-15）· **从未上机运行**
//
// 本文件在 Linux 上编写。**已过 `swiftc ios/*.swift`（-typecheck + -emit-library）** ——
// 2026-10-15 那次全目录真编译（同一轮还当场抓出一处闭包里的 `continue`，见 RarePanel.swift）；
// 但从未在设备或模拟器上跑过：**行为仍未验证**，别把「编过」读成「能用」。
// 见 ios/README.md「在 Mac 上第一件要做的事」：先让它编译过，再谈功能。
//
// 符号面板：引擎符号库的**展示层**（表头「‹ 返回」+ 竖向滚动的等宽网格）。
//
// 为什么单独一个文件：键位行是**编译期常量**（`ModeKeyTables.letterRows`，
// 2026-10-14 由 `KeyboardLayout` 移出 —— 那里顶着 500 行上限），
// 符号是**运行时数据**（引擎给的常用集），生命周期也不同（键位行建一次，
// 符号每次开面板重取）。顺带把 `KeyboardLayout.swift` 压回本仓的 500 行源码上限内。
//
// 数据来自 `OpiEngine.commonSymbols()` —— 它是 `opi_symbol_blocks()`（只回 common 块）
// 与 `opi_symbols_in_block(id)` 的并集，**不在 Swift 里另抄一份符号表**：
// 本项目已被「同一语义抄多份」坑过，而 Android 侧同样只把符号交给引擎
// （`SymbolCatalog` + `SymbolPanel`，见 `android/app/src/main/kotlin/xyz/erik/opi/keyboard/`）。

import CoreText
import UIKit

/// 符号网格。只负责画与发射点击，**不上屏、不碰引擎**。
final class SymbolPanel: UIView {

    /// 点中一个符号。上屏由控制器做（它才知道 textDocumentProxy）。
    var onPick: ((String) -> Void)?

    /// 左上角「‹ 返回」：与其他面板同一条路 —— 回当前输入模式的键面，
    /// **不是**系统键盘、也不经过设置（2026-10-21 用户裁决）。
    var onClose: (() -> Void)?

    /// 每行几个（与 Android `SymbolPanel` 的网格同粒度；compact 降 6）。
    private var perRow = 8
    /// 行高（compact 32 / 常规 40）。⚠️ 未编译：40pt 是拍的，真机上按键高调。
    /// 滚动视图里的行**必须**有明确高度 —— `KeyboardLayout` 的字母层用的是
    /// `.fillEqually`（按容器高度平分），那在滚动视图里会退化成 0 高。
    private var rowHeight: CGFloat = 40
    private var compact = false
    /// 最近一次的符号表（compact 翻转时按新列数重画；不含字形过滤丢掉的项）。
    private var symbols: [String] = []

    /// 字形判定用的探针字体：与符号键实际用的一致（系统字体、正文尺寸）。
    /// ⚠️ 未编译：尺寸只要非 0 即可（`CTFontGetGlyphsForCharacters` 只问映射）。
    /// 2026-10-13：由 `private` 放开成 internal —— `EmojiPanel` 也要用同一颗探针字体
    /// （它同样要过 `canRender`）。**别在那边再造一颗**：两份字体参数一旦漂开，
    /// 「同一台机器上符号过得了、表情过不了」这种不一致没有任何报错。
    static let probeFont = UIFont.systemFont(ofSize: 17)

    private let header = KeyboardPanelHeader(title: OpiText.t("Symbols"), hint: OpiText.t("Tap a symbol to insert"))
    private let scroll = UIScrollView()
    private let stack = UIStackView()

    init() {
        super.init(frame: .zero)
        header.onBack = { [weak self] in self?.onClose?() }
        scroll.showsVerticalScrollIndicator = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        for v in [header, scroll] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }

        // ⚠️ 未编译：滚动的约束写法（contentLayoutGuide 定内容、宽度钉 frameLayoutGuide
        // 防横向滚动）是候选栏那套的竖向版本，Mac 上确认一遍。
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used: programmatic layout") }

    /// 与其他面板一致：深色皮肤下让表头也读得清。
    func applyTheme(_ p: KeyboardPalette) {
        backgroundColor = p.panelBg
        header.applyTheme(p)
    }

    /// 装入符号（来自 `OpiEngine.commonSymbols()`）。
    ///
    /// 空列表**不休假成空白**：它多半是「引擎还没就绪 / 词库没装上」而不是
    /// 「真的没有符号」，留白会让用户以为键盘坏了 —— 与 fcitx5 轨「词库损坏时
    /// 插件静默全失效」是同一个坑，所以画一行可见的提示。
    ///
    /// ⚠️ 调用方每开一次面板就重取一次、本层**不做缓存**：空结果是「没拿到」，
    /// 缓存它会让面板从此永远空（Android `SymbolCatalog` 踩过这个坑，
    /// 见那里「空结果不写进缓存」的注释）。
    /// 本机字体画不画得出这个字形 —— 与 Android `SymbolCatalog.canRenderGlyph`
    /// （`Paint.hasGlyph`）**同功能**，用 iOS 的原语：CoreText 要字库的真实映射。
    ///
    /// 来由（2026-10-12 用户报障「有个表情显示是长方形框」，Android 侧修的）：
    /// 引擎给的表里可能有本机字体没覆盖的码位（如 Unicode 17.0 的新表情），
    /// 硬画出来就是一个空心矩形。
    ///
    /// ⚠️ **只判单码位**：多码位序列（组合字符、ZWJ）在字库里问的是「整串连字」，
    /// 会误判成没有 —— 把本来能显示的整类藏掉比留一个空心框更坏（同 Android 口径）。
    ///
    /// 2026-10-21 用户报障：只问主字体（`UIFont.systemFont`）会把 SF 没覆盖的符号
    /// **全部过滤**，面板只剩「符号库未就绪」。主字体查不到时必须让
    /// `CTFontCreateForString` 按字符串挑出实际回退字体（Apple 字体级联）再问一次。
    static func canRender(_ text: String, font: UIFont) -> Bool {
        // ⚠️ 按**码点**判（`unicodeScalars.count`），别按 `utf16.count`：
        // 后者会把代理对（emoji 全是）当成「多码位」直接放行 —— 而正是 U+1FAEB
        // 这种代理对才需要判（我第一版就写成这样，注释与代码相反，改前先看这条）。
        // ⚠️ 2026-10-13 订正：这里原先是 `count > 1`，**判反了**（b55e3b5 引入）。
        // 判反的后果是两头都错：单码位（正是要判的 U+1FAEB 那种）直接放行、从不被过滤，
        // 而多码位（旗帜/家庭/键帽）反倒拿去问「整串连字有没有字形」→ 误判成没有 →
        // 把上面注释说不该藏的整类藏掉。Android 侧是 `codePointCount > 1 || hasGlyph`，
        // 两边语义现在逐字对齐。
        guard text.unicodeScalars.count == 1 else { return true }
        let base = CTFontCreateWithName(font.fontName as CFString, font.pointSize, nil)
        var chars = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        if CTFontGetGlyphsForCharacters(base, &chars, &glyphs, chars.count),
           glyphs.contains(where: { $0 != 0 }) {
            return true
        }
        // 主字体没覆盖：让 CoreText 按整串挑实际回退字体再问。`CFRange` 的单位是
        // UTF-16 码元（不是 unicodeScalars），长度必须取 `utf16.count`。
        let fallback = CTFontCreateForString(
            base, text as CFString, CFRangeMake(0, CFIndex(text.utf16.count))
        )
        var fallbackGlyphs = [CGGlyph](repeating: 0, count: chars.count)
        let ok = CTFontGetGlyphsForCharacters(
            fallback, &chars, &fallbackGlyphs, chars.count
        )
        // 全 0 字形也算没有（字库给了映射但画不出 —— 防御性，实测未见）
        return ok && fallbackGlyphs.contains { $0 != 0 }
    }

    func setSymbols(_ symbols: [String]) {
        self.symbols = symbols
        renderSymbols()
    }

    /// 按最近一次数据重画网格（compact 翻转时也走这里）。
    private func renderSymbols() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        // 空输入 = 引擎没就绪（2026-10-21 核对：common 块在 symbols.tsv 里非空）。
        guard !symbols.isEmpty else {
            stack.addArrangedSubview(BarButton(title: OpiText.t("(Symbol library not ready)")) {})
            return
        }
        // 渲染前过一道字形可用性（见 canRender 的头注）。**全被过滤时退回不过滤**：
        // 全部不可画比字体探测本身失败更可疑，不能因此把整库藏掉（2026-10-21 报障）。
        let renderable = symbols.filter { Self.canRender($0, font: Self.probeFont) }
        let visible = renderable.isEmpty ? symbols : renderable
        for start in stride(from: 0, to: visible.count, by: perRow) {
            let end = min(start + perRow, visible.count)
            let row = makeRow(Array(visible[start..<end]))
            row.heightAnchor.constraint(equalToConstant: rowHeight).isActive = true
            stack.addArrangedSubview(row)
        }
        // 换了一批符号就把滚动位置收回顶部 —— 否则上一批的滚动偏移会留着，
        // 面板看起来像「打开就是空的」（内容其实在视口上方）。
        scroll.setContentOffset(.zero, animated: false)
    }

    /// 响应式降档（2026-10-23）：列数/行高降一档后按最近一次数据重画。
    func setCompact(_ on: Bool) {
        guard on != compact else { return }
        compact = on
        perRow = on ? 6 : 8
        rowHeight = on ? 32 : 40
        if !symbols.isEmpty { renderSymbols() }
    }

    /// 释放绘制内容（面板关闭时由 `isHidden` 调）。符号表本身很小，也一并丢掉 ——
    /// 反正控制器每次打开符号层都会重新 `setSymbols`。
    func releaseContent() {
        symbols = []
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    /// 关闭 = 释放（同 `EmojiPanel`：同值重复赋值也会触发 didSet，只在刚变隐藏时清）。
    override var isHidden: Bool {
        didSet { if isHidden, !oldValue { releaseContent() } }
    }

    private func makeRow(_ texts: [String]) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 5
        row.distribution = .fillEqually
        for t in texts {
            row.addArrangedSubview(BarButton(title: t) { [weak self] in
                self?.onPick?(t)
            })
        }
        return row
    }
}
