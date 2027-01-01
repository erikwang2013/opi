// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.pet

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * 项目宠物「小欧」—— 一枚键帽精灵（docs/opi-pet.svg 的 Compose 复刻）。
 *
 * 身体是键盘键帽（输入法的本体），正面是笑脸且嘴为字母 O（Open），头顶是拼音
 * 声调符号天线（朱砂色，全图唯一暖色），侧壁刻 OPI，底部有按键涟漪。
 *
 * 坐标沿用 SVG 的 240x250 设计空间，按目标尺寸等比缩放 —— 改宠物只需同步
 * docs/opi-pet.svg 与这里的常量，二者共享同一套几何。
 *
 * 十二种表情（笑 / 欢乐 / 哭 / 沮丧 / 惊恐 / 愤怒 / 撒娇 / 卖萌 / 讨好 / 敲打 /
 * 捂脸 / 吐舌头）的设计对照见 docs/opi-pet-forms.svg；
 * **表情的活真源是本文件**（静态基准仍是 docs/opi-pet.svg）。
 */

/**
 * 宠物情绪。前五枚由输入状态推导（[petMood]），不自己维护状态。
 *
 * 枚举顺序是跨端契约（鸿蒙端逐值镜像），新成员只能加在末尾 —— 2026-10-17 追加的
 * [CRYING] / [TERRIFIED] / [ANGRY]、2026-10-18 追加的六枚表情都是按这条规矩落在末尾的。
 *
 * 后九枚**不由 [petMood] 产出**：它们不对应引擎状态，是移动端顶部宠物条十二形态轮播的
 * 表情能力（笑 / 欢乐 / 哭 / 沮丧 / 惊恐 / 愤怒 / 撒娇 / 卖萌 / 讨好 / 敲打 / 捂脸 /
 * 吐舌头，见 `android/.../ime/PetStrip.kt`）。
 */
enum class PetMood {
    IDLE,
    WAITING,
    PUZZLED,
    SLEEPY,
    DEGRADED,
    CRYING,
    TERRIFIED,
    ANGRY,

    /** 撒娇：眨眼 + 爱心。 */
    COQUETTISH,

    /** 卖萌：水汪汪大眼 + 金色星星。 */
    CUTE,

    /** 讨好：上抬的瞳孔 + 薄荷色小菱形。 */
    PLEASING,

    /** 敲打：专注眯眼 + 琥珀色动作线。 */
    KNOCKING,

    /** 捂脸：一只手盖住右脸。 */
    FACE_PALM,

    /** 吐舌头：眨眼 + 粉色舌头。 */
    TONGUE_OUT,
}

/**
 * 由当前输入状态推导情绪（纯函数，无 Android 依赖，JVM 单测覆盖）。
 *
 * - 词库没装上（跑在内置词库上）→ [PetMood.DEGRADED] 天线折断。优先于一切：这是
 *   引擎自己的状态，与用户打了什么无关 —— 此时绝不能拿 [PetMood.PUZZLED] 冒充，
 *   后者的定义是「用户打错了」，不是「引擎坏了」。
 * - 学习关闭 → [PetMood.SLEEPY] 睡着了，不记事
 * - 缓冲为空 → [PetMood.IDLE] 安静待命（英文/数字模式直传时同样是空缓冲）
 * - 有候选 → [PetMood.WAITING] 竖起天线等你挑
 * - 有缓冲无候选 → [PetMood.PUZZLED] 乱码拼音，它也没辙
 *
 * @param dictionaryDegraded 引擎是否降级（词库装载失败）。默认 `false` 是有意的：
 *   宿主接上真信号之前，现有调用方不受影响。
 */
fun petMood(
    buffer: String,
    candidateCount: Int,
    learnerEnabled: Boolean,
    dictionaryDegraded: Boolean = false,
): PetMood = when {
    dictionaryDegraded -> PetMood.DEGRADED
    !learnerEnabled -> PetMood.SLEEPY
    buffer.isEmpty() -> PetMood.IDLE
    candidateCount > 0 -> PetMood.WAITING
    else -> PetMood.PUZZLED
}

/**
 * 小欧的配色。默认值即 [Default]（浅色底，与 docs/opi-pet.svg 一致）；
 * 深色底宿主传 [Dark]，否则青色描边会糊进深色背景、键帽棱线消失。
 */
data class PetPalette(
    /** 青：结构描边 */
    val primary: Color = Color(0xFF2E8B80),
    /** 深青：眼睛与刻字 */
    val shade: Color = Color(0xFF1E6B63),
    /** 朱砂：声调天线（全图唯一暖色） */
    val accent: Color = Color(0xFFD9553F),
    /** 键帽侧壁 */
    val skirt: Color = Color(0xFFE9F3F1),
    /** 键帽正面 */
    val plate: Color = Color.White,
) {
    companion object {
        /** 浅色底（Android 设置页 / 候选栏）。 */
        val Default = PetPalette()

        /**
         * 深色底（Windows 候选窗 #2D2D2D）：描边与天线提亮，键帽正面压到近白但
         * 不纯白，避免在深色窗里过曝成一块死白。
         */
        val Dark = PetPalette(
            primary = Color(0xFF57C9BB),
            shade = Color(0xFF1E6B63),
            accent = Color(0xFFE8705A),
            skirt = Color(0xFFD6EAE7),
            plate = Color(0xFFF6FAFA),
        )
    }
}

/** 设计空间（与 SVG viewBox 相同）。 */
private const val CANVAS_W = 240f
private const val CANVAS_H = 250f

/**
 * 画一只小欧。
 *
 * 无障碍：这些落点**不用**挂 semantics —— 小欧画在 `Canvas` 没有 `contentDescription`
 * 的那条重载上（Spacer + drawBehind，不产语义节点），读屏跳过它是**有意的口径**
 * （已裁决）：小欧是装饰性 mascot，语义由它旁边的文本承担（候选栏 / 符号面板的
 * 「无匹配」、设置页的「小欧醒着…」）；ImeScreen 的待命位旁边没有文本，那里是空缓冲，
 * 本就无可播报的信息。`Canvas` 另有带 `contentDescription` 的重载，要改用那条时先看边界。
 * 边界：若小欧将来成了某处的**唯一**信号（旁边再无文本），这条口径要重审。
 * 参考：iOS 侧「每个键缺 `accessibilityLabel`」是另一回事，见 docs/install/ios.md 的 L3。
 *
 * @param mood 情绪，决定眼睛、嘴、天线与情绪点缀色；状态推导用 [petMood]，移动端
 *   顶部宠物条另按六形态轮播（[PetMood.CRYING] / [PetMood.TERRIFIED] / [PetMood.ANGRY]
 *   只从那处来）。
 * @param palette 配色；深色底宿主传 [PetPalette.Dark]。
 * @param size 键帽宽度（高度按 240:250 自动推导）。
 * @param showLegend 是否在侧壁刻 OPI —— 小于 64dp 时刻字只剩几像素高，会糊成
 *   一团脏点，默认按尺寸自动关闭（候选栏里的小欧就不带刻字）。
 * @param animate 是否套用 [petMotion] 情绪动效（桌面设置页/贴纸格）。默认 `false`：
 *   贴纸渲染入口与结果稳定无关的场景必须保持静态（`gen_pet_stickers.py` 的 PNG
 *   直接来自这里的静态绘制）。
 */
@Composable
fun OpiPet(
    mood: PetMood = PetMood.IDLE,
    modifier: Modifier = Modifier,
    palette: PetPalette = PetPalette.Default,
    size: Dp = 72.dp,
    showLegend: Boolean = size >= 64.dp,
    animate: Boolean = false,
) {
    val measurer = rememberTextMeasurer()
    val phase = if (animate) rememberPetMotionPhase() else null
    val motion = if (phase != null) Modifier.petMotion(mood, phase) else Modifier
    Canvas(modifier.size(width = size, height = size * CANVAS_H / CANVAS_W).then(motion)) {
        drawOpiPet(mood, palette, showLegend, measurer)
    }
}

/**
 * 在任意 [DrawScope] 里画一只小欧（非 Composable 场景的入口，如窗口图标 Painter）。
 *
 * 与 [OpiPet] **同一套形状代码**（下面那个 drawPet）——同一只小欧，别做第二套。
 * 尺寸按本 scope 的宽度换算（与 [OpiPet] 的 u 完全同式）；画高 ≥ 240/236 宽的
 * scope 都不会裁到（内容竖向只占 ~236/240 设计单位）。
 *
 * @param showLegend 要刻 OPI 时才需要 [measurer]（无文本环境传 null，自动不刻）。
 */
fun DrawScope.drawOpiPet(
    mood: PetMood = PetMood.IDLE,
    palette: PetPalette = PetPalette.Default,
    showLegend: Boolean = false,
    measurer: TextMeasurer? = null,
) {
    drawPet(mood, size.width / CANVAS_W, measurer, showLegend && measurer != null, palette)
}

private fun DrawScope.drawPet(
    mood: PetMood,
    u: Float,
    measurer: TextMeasurer?,
    legend: Boolean,
    palette: PetPalette,
) {
    val primary = palette.primary
    val shade = palette.shade
    val accent = palette.accent
    val skirt = palette.skirt
    val plate = palette.plate
    val stroke = 5f * u
    val sleepy = mood == PetMood.SLEEPY
    val puzzled = mood == PetMood.PUZZLED
    val waiting = mood == PetMood.WAITING
    val broken = mood == PetMood.DEGRADED
    val crying = mood == PetMood.CRYING

    // 情绪底色（2026-10-17 六形态）：键帽正面按情绪带一层极淡的色。配下面的腮红 /
    // 眼泪 / 冷汗 / 怒气符号，把「有色彩感」落在小欧本体上，而不只是条底背景。
    // 睡着与降级保持原白 —— 那两枚说的是「不记事 / 引擎坏了」，不玩情绪。
    val face = when (mood) {
        PetMood.IDLE -> Color(0xFFFFFAF0)
        PetMood.WAITING -> Color(0xFFFFF2F4)
        PetMood.CRYING -> Color(0xFFEEF6FF)
        PetMood.PUZZLED -> Color(0xFFF2F3F7)
        PetMood.TERRIFIED -> Color(0xFFF2ECFC)
        PetMood.ANGRY -> Color(0xFFFFF0E9)
        PetMood.COQUETTISH -> Color(0xFFFFF0F5)
        PetMood.CUTE -> Color(0xFFFFF9E8)
        PetMood.PLEASING -> Color(0xFFEFFAF5)
        PetMood.KNOCKING -> Color(0xFFFFF4E6)
        PetMood.FACE_PALM -> Color(0xFFFFF0EE)
        PetMood.TONGUE_OUT -> Color(0xFFFFF0F6)
        else -> plate
    }

    // 落地投影 + 底部按键涟漪（与 docs/opi-pet.svg 同几何）。
    // 小尺寸下几乎看不见，但文件头承诺「共享同一套几何」，缺了它这句话就不成立。
    drawOval(
        color = Color(0xFF22272E),
        topLeft = Offset(48f * u, 198f * u),
        size = Size(144f * u, 16f * u),
        alpha = 0.08f,
    )
    drawPath(
        Path().apply {
            moveTo(74f * u, 214f * u)
            quadraticTo(120f * u, 228f * u, 166f * u, 214f * u)
        },
        primary,
        alpha = 0.5f,
        style = Stroke(4f * u, cap = StrokeCap.Round),
    )
    drawPath(
        Path().apply {
            moveTo(92f * u, 226f * u)
            quadraticTo(120f * u, 236f * u, 148f * u, 226f * u)
        },
        primary,
        alpha = 0.28f,
        style = Stroke(4f * u, cap = StrokeCap.Round),
    )

    // 天线：声调符号 ˉ（一声）。睡着时整体垂下来；引擎降级时折断 ——
    // 杆变短、断口两侧不连，断掉的上半截带着朱砂横线绕断口斜挂 62°。
    // 沮丧垂 10°、哭垂 30°：情绪跟着天线走（六形态）。
    if (broken) {
        drawLine(
            color = primary,
            start = Offset(120f * u, 52f * u),
            end = Offset(120f * u, 37f * u),
            strokeWidth = stroke,
            cap = StrokeCap.Round,
        )
        rotate(degrees = 62f, pivot = Offset(120f * u, 37f * u)) {
            drawLine(
                color = primary,
                start = Offset(120f * u, 37f * u),
                end = Offset(120f * u, 28f * u),
                strokeWidth = stroke,
                cap = StrokeCap.Round,
            )
            drawLine(
                color = accent,
                start = Offset(103f * u, 20f * u),
                end = Offset(137f * u, 20f * u),
                strokeWidth = 7f * u,
                cap = StrokeCap.Round,
            )
        }
    } else {
        rotate(
            degrees = when {
                sleepy -> 24f
                crying -> 30f
                puzzled -> 10f
                mood == PetMood.COQUETTISH -> -8f
                else -> 0f
            },
            pivot = Offset(120f * u, 48f * u),
        ) {
            drawLine(
                color = primary,
                start = Offset(120f * u, 52f * u),
                end = Offset(120f * u, if (waiting) 24f * u else 28f * u),
                strokeWidth = stroke,
                cap = StrokeCap.Round,
            )
            drawLine(
                color = accent,
                start = Offset(103f * u, if (waiting) 14f * u else 20f * u),
                end = Offset(137f * u, if (waiting) 14f * u else 20f * u),
                strokeWidth = 7f * u,
                cap = StrokeCap.Round,
            )
        }
    }

    // 手臂：先画，接缝交给键帽正面压住。
    for (dir in listOf(-1f, 1f)) {
        val inner = Offset((120f + dir * 62f) * u, 118f * u)
        val outer = Offset((120f + dir * 84f) * u, 128f * u)
        drawLine(primary, inner, outer, strokeWidth = 17f * u, cap = StrokeCap.Round)
        drawLine(face, inner, outer, strokeWidth = 7f * u, cap = StrokeCap.Round)
    }

    // 键帽侧壁（上沿被正面盖住），刻 OPI。
    val skirtPath = Path().apply {
        moveTo(54f * u, 140f * u)
        lineTo(44f * u, 184f * u)
        quadraticTo(42f * u, 202f * u, 62f * u, 202f * u)
        lineTo(178f * u, 202f * u)
        quadraticTo(198f * u, 202f * u, 196f * u, 184f * u)
        lineTo(186f * u, 140f * u)
        close()
    }
    drawPath(skirtPath, skirt)
    drawPath(skirtPath, primary, style = Stroke(stroke, join = StrokeJoin.Round))
    if (legend && measurer != null) {
        val layout = measurer.measure(
            AnnotatedString("OPI"),
            TextStyle(
                color = shade,
                // u 已是「像素 / 设计单位」，toSp() 抵消 density×fontScale，
                // 使刻字最终恰好落在 21*u 像素上——宠物是图形，不该跟随系统字号缩放。
                fontSize = (21f * u).toSp(),
                fontWeight = FontWeight.Bold,
                fontFamily = FontFamily.Monospace,
                letterSpacing = (4.5f * u).toSp(),
            ),
        )
        // SVG 的 y="187" 是**基线**，而 drawText 的 topLeft 是**文字框左上角**。
        // 早先按「框心落在 172」摆放，实际基线约在 176 —— 比设计稿高 11 个设计单位
        // （72dp 宠物上约 3dp），刻字几乎贴住键帽正面下沿。用 firstBaseline 严格对齐。
        val top = Offset(
            (120f * u - layout.size.width / 2f),
            187f * u - layout.firstBaseline,
        )
        drawText(layout, topLeft = top)
    }

    // 键帽正面（情绪底色，白/淡彩）。
    drawRoundRect(
        color = face,
        topLeft = Offset(52f * u, 46f * u),
        size = Size(136f * u, 104f * u),
        cornerRadius = CornerRadius(20f * u),
    )
    drawRoundRect(
        color = primary,
        topLeft = Offset(52f * u, 46f * u),
        size = Size(136f * u, 104f * u),
        cornerRadius = CornerRadius(20f * u),
        style = Stroke(stroke),
    )

    drawPetFace(mood, u, stroke, face, plate, primary, shade)
}
