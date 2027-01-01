// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.dp

/**
 * 工具条与菜单的**自绘矢量图标**（24×24 视口，线稿风格）。
 *
 * 为什么不引 `material-icons-extended`：那是数千个图标的整包依赖，而本模块没有
 * 裁剪配置（IME 是常驻进程，包体积实打实）—— 为四个图标拉整包不值当。
 * [docs/opi-pet.svg] 的既有先例也是自绘矢量。
 *
 * 全部**线稿 + `strokeLineCap.Round`**：图标颜色由调用方 `Icon(tint=…)` 决定
 * （这里填黑仅作占位，`Icon` 会整体染色），故换肤时图标跟着工具条色走。
 */
object OpiIcons {

    /** 表情入口（笑脸）。 */
    val Emoji: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiEmoji",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 头（整圆：两段半圆闭合）
                moveTo(12f, 3f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, 18f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, -18f)
                close()
                // 双眼（短竖线 + 圆头 = 点）
                moveTo(9f, 9.2f)
                lineTo(9f, 10.2f)
                moveTo(15f, 9.2f)
                lineTo(15f, 10.2f)
                // 笑弧（椭圆弧，浅弧向下鼓）
                moveTo(8f, 13.6f)
                arcToRelative(4.2f, 3.2f, 0f, false, false, 8f, 0f)
            }
        }.build()
    }

    /** 输入模式入口（键盘：外框 + 几个键点 + 空格条）。 */
    val InputMode: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiInputMode",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                moveTo(3f, 6f)
                lineTo(21f, 6f)
                lineTo(21f, 18f)
                lineTo(3f, 18f)
                close()
                // 键点两条 + 空格条
                moveTo(7f, 9.5f)
                lineTo(10f, 9.5f)
                moveTo(7f, 12.5f)
                lineTo(10f, 12.5f)
                moveTo(7f, 15f)
                lineTo(17f, 15f)
            }
        }.build()
    }

    /** 语音输入（话筒：胶囊 + U 形托架 + 底座）。空格键长按入口用。 */
    val Mic: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiMic",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 胶囊
                moveTo(9f, 7f)
                arcToRelative(3f, 3f, 0f, false, true, 6f, 0f)
                lineTo(15f, 13f)
                arcToRelative(3f, 3f, 0f, false, true, -6f, 0f)
                close()
                // 托架（从两侧向下兜住胶囊）
                moveTo(6f, 11f)
                lineTo(6f, 12.5f)
                arcToRelative(6f, 6f, 0f, false, false, 12f, 0f)
                lineTo(18f, 11f)
                // 立杆 + 底座
                moveTo(12f, 18.5f)
                lineTo(12f, 21f)
                moveTo(9f, 21f)
                lineTo(15f, 21f)
            }
        }.build()
    }

    /** 键盘模式入口（滑杆：三档开关的通用写法）。 */
    val KeyboardMode: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiKeyboardMode",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 三根滑轨
                moveTo(4f, 7f)
                lineTo(20f, 7f)
                moveTo(4f, 12f)
                lineTo(20f, 12f)
                moveTo(4f, 17f)
                lineTo(20f, 17f)
                // 三个旋钮（短竖线加粗表意：位置各不同）
                moveTo(9f, 5.6f)
                lineTo(9f, 8.4f)
                moveTo(15f, 10.6f)
                lineTo(15f, 13.4f)
                moveTo(7f, 15.6f)
                lineTo(7f, 18.4f)
            }
        }.build()
    }

    /** 皮肤入口（调色板：圆 + 四枚颜料点 + 一角留缺口）。 */
    val Palette: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiPalette",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 盘身：整圆（两段半圆闭合，同 Emoji 的头部）
                moveTo(12f, 3f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, 18f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, -18f)
                close()
                // 四枚颜料点（短线段 + 圆头 = 点；位置错开，右下留远一点当「拇指缺口」的暗示）
                moveTo(8.6f, 8.2f)
                lineTo(8.6f, 9.2f)
                moveTo(15.4f, 8.6f)
                lineTo(15.4f, 9.6f)
                moveTo(8.0f, 13.4f)
                lineTo(8.0f, 14.4f)
                moveTo(13.2f, 15.2f)
                lineTo(13.2f, 16.2f)
            }
        }.build()
    }

    /** 返回（表情页工具条左格，2026-10-12）：一横一折的箭头。 */
    val ArrowBack: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiArrowBack",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                moveTo(20f, 12f)
                lineTo(4f, 12f)
                moveTo(11f, 5f)
                lineTo(4f, 12f)
                lineTo(11f, 19f)
            }
        }.build()
    }

    /** 搜索（表情页工具条右格）：镜圈 + 手柄。 */
    val Search: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiSearch",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                moveTo(11f, 4f)
                arcToRelative(7f, 7f, 0f, true, true, 0f, 14f)
                arcToRelative(7f, 7f, 0f, true, true, 0f, -14f)
                close()
                moveTo(16f, 16f)
                lineTo(20.5f, 20.5f)
            }
        }.build()
    }

    /** 关闭/收起（菜单与面板右上角）。 */
    val Close: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiClose",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                moveTo(6f, 6f)
                lineTo(18f, 18f)
                moveTo(18f, 6f)
                lineTo(6f, 18f)
            }
        }.build()
    }

    /**
     * 收起键盘（2026-10-10 用户裁决「隐藏键盘按钮图标不要用 x」）：
     * 向下折角（⌄ 的线稿版）—— 输入法「收起」的通用语；✕ 语义是关闭，仍归 [Close]
     * （关面板/关页在用，两者别混）。
     */
    val KeyboardHide: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiKeyboardHide",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 2.0f) {
                moveTo(6f, 10f)
                lineTo(12f, 16f)
                lineTo(18f, 10f)
            }
        }.build()
    }

    /** 设置入口（齿轮，2026-10-22）：环 + 八枚齿 + 轴孔，齿沿 45° 均匀分布。 */
    val Gear: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiGear",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 环（r=6，两段半圆闭合）
                moveTo(18f, 12f)
                arcToRelative(6f, 6f, 0f, true, true, 0f, 12f)
                arcToRelative(6f, 6f, 0f, true, true, 0f, -12f)
                close()
                // 八枚齿：从环上 r=6 向外到 r=8.4（0/45/…/315°）
                moveTo(18f, 12f)
                lineTo(20.4f, 12f)
                moveTo(16.24f, 16.24f)
                lineTo(17.94f, 17.94f)
                moveTo(12f, 18f)
                lineTo(12f, 20.4f)
                moveTo(7.76f, 16.24f)
                lineTo(6.06f, 17.94f)
                moveTo(6f, 12f)
                lineTo(3.6f, 12f)
                moveTo(7.76f, 7.76f)
                lineTo(6.06f, 6.06f)
                moveTo(12f, 6f)
                lineTo(12f, 3.6f)
                moveTo(16.24f, 7.76f)
                lineTo(17.94f, 6.06f)
                // 轴孔（r=2.4）
                moveTo(14.4f, 12f)
                arcToRelative(2.4f, 2.4f, 0f, true, true, 0f, 4.8f)
                arcToRelative(2.4f, 2.4f, 0f, true, true, 0f, -4.8f)
                close()
            }
        }.build()
    }

    /** 关于入口（圆里一个 i）。圆与 [Palette] 的盘身同一套两段半圆闭合的写法。 */
    val Info: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiInfo",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                moveTo(12f, 3f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, 18f)
                arcToRelative(9f, 9f, 0f, true, true, 0f, -18f)
                close()
                // i：一点 + 一竖（两段，别连成一竖 —— 那样就成了数字 1）
                moveTo(12f, 7.6f)
                lineTo(12f, 8.6f)
                moveTo(12f, 11.6f)
                lineTo(12f, 16.4f)
            }
        }.build()
    }

    /** 跨设备传输（工具条，2026-11-02）：电脑显示器 + 手机组合图标。 */
    val Transfer: ImageVector by lazy {
        ImageVector.Builder(
            name = "OpiTransfer",
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).apply {
            stroke(width = 1.8f) {
                // 电脑：屏幕 + 支架
                moveTo(2.5f, 5f)
                lineTo(15f, 5f)
                lineTo(15f, 14f)
                lineTo(2.5f, 14f)
                close()
                moveTo(8.75f, 14f)
                lineTo(8.75f, 17f)
                moveTo(6.5f, 17f)
                lineTo(11f, 17f)
                // 手机：机身 + 听筒线（与电脑右侧重叠，表示组合关系）
                moveTo(15.5f, 8.5f)
                lineTo(21.5f, 8.5f)
                lineTo(21.5f, 20f)
                lineTo(15.5f, 20f)
                close()
                moveTo(17.5f, 10f)
                lineTo(19.5f, 10f)
                moveTo(17.5f, 18.2f)
                lineTo(19.5f, 18.2f)
            }
        }.build()
    }
}

/**
 * 建一条线稿路径（本文件各图标的共同参数：只描边、不填充、圆头圆角）。
 * 抽出来只为参数一致 —— 不是为了复用花样。
 *
 * ⚠️ `fill = null` 是承重的，别"顺手补上颜色"：首版这里写的是
 * `fill = SolidColor(fill)`，于是**闭环子路径全被填成实心** —— 笑脸变实心圆饼、
 * 键盘变实心方块（2026-10-09 渲染复核抓到的，数值检查看不见这种形态）。
 * 填色交给 `Icon(tint=…)` 统一染色，本文件一律线稿。
 */
private fun ImageVector.Builder.stroke(
    width: Float,
    block: androidx.compose.ui.graphics.vector.PathBuilder.() -> Unit,
) {
    path(
        fill = null,
        stroke = SolidColor(Color.Black),
        strokeLineWidth = width,
        strokeLineCap = StrokeCap.Round,
        strokeLineJoin = androidx.compose.ui.graphics.StrokeJoin.Round,
        pathBuilder = block,
    )
}
