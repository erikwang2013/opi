// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 传输拖拽入口的离屏渲染探针（2026-12-31）：虚线框必须在画布上真的画出来。
//! 先例见 DictsRenderProbeTest。只验证「外围虚线存在且非纯色」，不证明真窗观感。

package xyz.erik.opi.candidate

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.remember
import androidx.compose.ui.ImageComposeScene
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import java.awt.image.BufferedImage
import java.io.ByteArrayInputStream
import java.io.File
import javax.imageio.ImageIO
import kotlin.math.abs
import org.jetbrains.skia.EncodedImageFormat
import org.junit.Assert.assertTrue
import org.junit.Test

class TransferDropZoneRenderProbeTest {

    private fun probe(): BufferedImage {
        val scene = ImageComposeScene(width = 560, height = 160, density = Density(1f)) {
            Box(Modifier.fillMaxSize().background(Paper)) {
                Column(Modifier.fillMaxSize().padding(16.dp)) {
                    val mode = remember { TransferPickerMode.FILES }
                    TransferDropZone(
                        mode = mode,
                        title = "File",
                        hint = "Any files, multiple selection",
                        enabled = true,
                        onPick = {},
                        onDrop = {},
                        report = {},
                    )
                }
            }
        }
        val png = try {
            scene.render()
            val img = scene.render()
            img.encodeToData(EncodedImageFormat.PNG)?.bytes ?: throw AssertionError("PNG 编码失败")
        } finally {
            scene.close()
        }
        val dir = File("/tmp/opi-render-probe").apply { mkdirs() }
        File(dir, "transfer-drop-zone.png").writeBytes(png)
        return ImageIO.read(ByteArrayInputStream(png)) ?: throw AssertionError("读不出 PNG")
    }

    @Test
    fun dashedBorderIsDrawnAroundDropZone() {
        val img = probe()
        // 盒子在 (16,16) 起、560-32 宽、96 高；沿四边中点/角部扫描青绿色像素（Teal 混白）。
        val teal = Teal.toArgb()
        val tr = (teal shr 16) and 0xFF
        val tg = (teal shr 8) and 0xFF
        val tb = teal and 0xFF
        var borderLike = 0
        var borderDark = 0
        for (y in 10 until 130) {
            for (x in 10 until 550) {
                val onFrame = (y in 12..20 || y in 104..114) && x in 14..546 ||
                    (x in 12..22 || x in 534..546) && y in 14..114
                if (!onFrame) continue
                val p = img.getRGB(x, y)
                val r = (p shr 16) and 0xFF
                val g = (p shr 8) and 0xFF
                val b = p and 0xFF
                // 青绿：G/B 明显高于 R，且不是纯白底（FCFCFA）
                if (g - r > 8 && b - r > 8) borderLike++
                if (abs(r - tr) + abs(g - tg) + abs(b - tb) < 120) borderDark++
            }
        }
        println("TransferDropZone borderLike=$borderLike borderDark=$borderDark")
        assertTrue(
            "虚线框没有画出来（borderLike=$borderLike, borderDark=$borderDark）",
            borderLike > 200,
        )
    }
}
