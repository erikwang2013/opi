// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.candidate.localizedComposingAnnouncement
import xyz.erik.opi.engine.EngineController
import xyz.erik.opi.engine.InputScheme
import xyz.erik.opi.engine.composingText
import xyz.erik.opi.keyboard.LocalKeyboardPalette
import xyz.erik.opi.keyboard.wubiRootsText

/**
 * 拼音行高度（dp）。与 [xyz.erik.opi.candidate.CANDIDATE_BAR_HEIGHT_DP] 同一条纪律：
 * 只在这里定义一次，`OpiImeService` 把它算进 IME 窗口高度、本行自己用它占位。
 */
const val COMPOSING_BAR_HEIGHT_DP = 38

/**
 * 顶部槽位是否该画**拼音行**（而不是空闲态的宠物条）。
 *
 * 判据 = 显示串/五笔提示非空，**或**引擎仍有缓冲/候选。后两条不是冗余：
 * · 9 键整段无匹时 `composingText()` 是空串（2026-10-13 裁决不落数字），但用户正在
 *   输入 —— 槽位必须继续由拼音行占着，不能切回宠物条（那会让拼音行看起来被藏了）；
 * · 「有候选 ⇒ 有拼音行」是产品硬要求（任务 2026-10-23）：候选出现的那一拍，
 *   顶部这行绝不能消失或换成装饰条。
 *
 * 纯函数，JVM 单测钉住（[ComposingRowVisibilityTest]）。
 */
internal fun composingRowActive(
    composingText: String,
    wubiHint: String,
    buffer: String,
    candidateCount: Int,
): Boolean = composingText.isNotEmpty() || wubiHint.isNotEmpty() ||
    buffer.isNotEmpty() || candidateCount > 0

/**
 * **拼音行**（2026-10-15 用户裁决「移动端的拼音在候选词上方显示，不要在输入框里」）。
 *
 * 这是对 2026-10-10「组合串进字段」那条裁决的**改判**：拼音不再靠
 * `InputConnection.setComposingText` 推进输入框，而是画在**候选行上方**这一行里
 * （主流移动输入法同款位置）。落点分工：
 * · 本行读 `EngineController.composingText()` —— 9/14 键显示分词读数（`ni'hao`；
 *   14 键的缓冲 `bu` 是按键符号，2026-10-27 起也取引擎读数），26/双拼/笔画
 *   显示原缓冲（字母/码串），读数空时 9 键**留空不落数字**（2026-10-11 那条仍在）；
 *   五笔（纯五笔）按字根组合显示（`wq` → `人 金`），不再把码串/编码提示的整串
 *   英文画在行里；混输保留原缓冲（可能是拼音，不能当字根读）。
 * · 输入框侧：`OpiImeService.pushComposingText` 现在只负责**收干净**可能残留的组合区
 *   （见那儿的注释），不再往里写拼音。
 *
 * 槽位**常驻**（空时不铺底色、只留高度）：与候选槽同一条理由 —— 条件挂载会让键区在
 * 「有没有拼音」之间伸缩，本机实测过那条路（键高 117px ↔ 89px）。
 *
 * 无障碍：**候选播报挂在本行**（缓冲 + 候选数）。它原先挂在候选栏的
 * 缓冲首格上，那格随本裁决撤掉（拼音已独立成行），语义节点跟着搬到这里 ——
 * 读屏只在「节点自身」语义变化时播报（Compose issue 225780131），故 contentDescription
 * 与 liveRegion 必须在同一块里给。
 */
@Composable
fun ComposingBar(controller: EngineController, modifier: Modifier = Modifier) {
    val p = LocalKeyboardPalette.current
    val display = controller.composingText()
    // 9 键读数空时**不再回退数字缓冲**（2026-10-24 用户报障：hou 显示成 468）；
    // 引擎已经用候选读音兜底，仍为空就留空行，反馈交给候选栏「无匹配」。
    val wubi = controller.inputScheme == InputScheme.WUBI
    val shown = composingPreviewText(
        display,
        controller.inputScheme,
        controller.wubiStyle,
        controller.wubiRootOverrides,
    )
    // 拼音/字根串可能比屏幕宽：不省略，横向滑动看完整串（2026-10-23 用户裁决）。
    // 每次内容变化自动滚到最右端，最新输入的尾巴始终可见；用户仍可拖回前面。
    val scroll = rememberScrollState()
    LaunchedEffect(shown) {
        // 等一帧拿到真实 maxValue（LaunchedEffect 早于布局时它是 0）。
        withFrameNanos { }
        scroll.animateScrollTo(scroll.maxValue)
    }
    Row(
        // heightIn(min)：常规字号下仍是 38dp 的固定槽位（窗口高度按它算）；系统字体
        // 放到 1.6×/2.0× 时让行自己长高，而不是把 18sp 的字上下裁掉。
        modifier = modifier.fillMaxWidth().heightIn(min = COMPOSING_BAR_HEIGHT_DP.dp)
            // 空槽不铺底（与候选槽同一条 2026-10-09 裁决）；有拼音时才起一条底色带。
            .let { if (shown.isEmpty()) it else it.background(sceneSurface(p.barBg, BAR_SCENE_ALPHA)) },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            modifier = Modifier.weight(1f).horizontalScroll(scroll)
                .padding(horizontal = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                shown,
                modifier = Modifier.semantics {
                    contentDescription = localizedComposingAnnouncement(
                        shown,
                        controller.candidates.size,
                        label = when {
                            !wubi -> "Pinyin"
                            controller.wubiStyle == 0 -> "Roots"
                            else -> "Code"
                        },
                    )
                    liveRegion = LiveRegionMode.Polite
                },
                fontSize = 18.sp,
                color = p.barBufferFg,
                maxLines = 1,
                softWrap = false,
                overflow = TextOverflow.Clip,
            )
        }
    }
}

/** 拼音行显示文本：纯五笔把码串换成字根组合（含长按选根）；混输/其余方案原样显示。 */
internal fun composingPreviewText(
    display: String,
    scheme: InputScheme,
    wubiStyle: Int,
    rootOverrides: Map<Int, String> = emptyMap(),
): String =
    if (scheme == InputScheme.WUBI && wubiStyle == 0) wubiRootsText(display, rootOverrides) else display
