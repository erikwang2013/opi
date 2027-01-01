// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 状态栏窗位置钳制（从 StatusBar.kt 拆出守 500 行门禁）。

package xyz.erik.opi.candidate

import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.WindowPosition

/** 尺寸变大后把位置钳回可见区域，避免右侧/底部（含设置按钮）跑出屏幕。 */
internal fun clampWindowPosition(pos: WindowPosition, width: Int, height: Int): WindowPosition {
    val bounds = virtualScreenBounds()
    val maxX = (bounds.x + bounds.width - width).coerceAtLeast(bounds.x)
    val maxY = (bounds.y + bounds.height - height).coerceAtLeast(bounds.y)
    return WindowPosition(
        pos.x.value.toInt().coerceIn(bounds.x, maxX).dp,
        pos.y.value.toInt().coerceIn(bounds.y, maxY).dp,
    )
}
