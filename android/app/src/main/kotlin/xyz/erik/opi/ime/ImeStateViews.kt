// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import xyz.erik.opi.engine.EngineMode
import xyz.erik.opi.ime.ImeState.View

/**
 * ImeState 的平铺候选视图与搜索态辅助（从 ImeState.kt 拆出守 500 行门禁）。
 * 状态字段与主类共用，同包 internal 访问；调用形状不变（`state.expandCandidates()` 等）。
 */

// ---- 平铺候选视图（2026-10-16 裁决：左右翻页改「替换键盘平铺」+ 上下滑翻页；
// 视图实现 CandidateTiledView、状态机 ImeStateTiledTest）----

/** 折叠行右端 ⌄ 进入：占满「候选｜工具条」共用格与键盘区（竖向滑动翻页）。 */
internal fun ImeState.expandCandidates() {
    controller.setTiledFetch(true)
    view = View.CANDIDATES_TILED
}

/** 平铺视图「返回」：回键盘，**不动引擎、不清缓冲**（还要接着选就接着打）。 */
internal fun ImeState.collapseCandidates() {
    if (view == View.CANDIDATES_TILED) { controller.setTiledFetch(false); view = View.QWERTY }
}

/** 「候选｜工具条」共用格的**单一判据**（英文提示条 / 缓冲非空 / 有候选）：
 * ImeScreen 用它选画候选还是工具条，平铺自动收拢用同一支。 */
internal val ImeState.candidatesShowable: Boolean
    get() = controller.mode == EngineMode.ENGLISH ||
        controller.buffer.isNotEmpty() ||
        controller.candidates.isNotEmpty()

/** 平铺里候选用尽（选词 / ⌫ 退到空）→ 自动收拢，否则键盘回不来。 */
internal fun ImeState.collapseIfNoCandidates() {
    if (!this.candidatesShowable) this.collapseCandidates()
}

/** 仅关闭搜索叠盘（对齐 flutter _closeSearch：失焦但保留输入）。 */
internal fun ImeState.closeSearch() {
    searchActive = false
}

// ---- 搜索态 qwerty 路由（叠盘键位） ----

/** 搜索文本统一入口：TextField 键入与 qwerty 搜索盘共用，防抖由此触发。 */
internal fun ImeState.updateSearchText(text: String) {
    searchText = text
    cancelDebounce()
    pendingDebounce = debouncer.schedule(ImeState.SEARCH_DEBOUNCE_MS) {
        searchQuery = searchText.trim()
    }
}

internal fun ImeState.searchKey(ch: String) = this.updateSearchText(searchText + ch)

internal fun ImeState.searchSpace() = this.searchKey(" ")

/** 按码点删除（emoji 等代理对不拆半）。 */
internal fun ImeState.searchBackspace() {
    val t = searchText
    if (t.isEmpty()) return
    val cp = t.codePointBefore(t.length)
    this.updateSearchText(t.dropLast(Character.charCount(cp)))
}

/** 搜索框焦点联动（TextField onFocusChanged）。 */
internal fun ImeState.onSearchFocus(focused: Boolean) {
    searchActive = focused
}
