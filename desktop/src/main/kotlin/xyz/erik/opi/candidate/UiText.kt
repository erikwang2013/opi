// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 设置/关于页的中英语言层（2026-11-02）。只翻译这两类页面，键面与候选保持原样。
//! 翻译表与 Android 共用 `shared/i18n/en-zh.tsv`；精确匹配 → 最长前缀匹配。

package xyz.erik.opi.candidate

import androidx.compose.foundation.layout.Row
import androidx.compose.material.LocalTextStyle
import androidx.compose.material.Text as MaterialText
import androidx.compose.material.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp

internal object UiLang {
    var english by mutableStateOf(false)
        private set

    private var language = ""
    // 英文键 → 中文（中文界面用）；中文旧文案 → 英文键（兼容未迁移的数据值/旧串）。
    private var enToZh: Map<String, String> = emptyMap()
    private var zhToEn: Map<String, String> = emptyMap()
    private var enPrefixes: List<Pair<String, String>> = emptyList()
    private var zhPrefixes: List<Pair<String, String>> = emptyList()
    private var templates: List<Pair<String, String>> = emptyList()
    private var templateReady = false

    private fun matchParts(parts: List<String>, text: String): List<String>? {
        if (parts.size == 1) return if (text == parts[0]) emptyList() else null
        if (!text.startsWith(parts[0])) return null
        var idx = parts[0].length
        val caps = ArrayList<String>(parts.size - 1)
        for (i in 1 until parts.size) {
            val part = parts[i]
            if (i == parts.lastIndex) {
                if (!text.endsWith(part) || text.length - part.length < idx) return null
                caps += text.substring(idx, text.length - part.length)
            } else {
                val j = text.indexOf(part, idx)
                if (j < 0) return null
                caps += text.substring(idx, j)
                idx = j + part.length
            }
        }
        return caps
    }

    private fun fill(template: String, caps: List<String>): String {
        var out = template
        for (cap in caps) out = out.replaceFirst("%s", cap)
        return out
    }

    fun init(language: String) {
        if (this.language == language && (language == "zh" || enToZh.isNotEmpty())) {
            english = language == "en"
            return
        }
        this.language = language
        english = language == "en"
        if (enToZh.isEmpty()) {
            val pairs = runCatching {
                UiLang::class.java.getResourceAsStream("/en-zh.tsv")
                    ?.bufferedReader(Charsets.UTF_8)?.useLines { lines ->
                        lines.mapNotNull { line ->
                            if (line.isBlank() || line.startsWith("#")) return@mapNotNull null
                            val tab = line.indexOf('\t')
                            if (tab <= 0) return@mapNotNull null
                            line.substring(0, tab) to line.substring(tab + 1)
                        }.toList()
                    } ?: emptyList()
            }.getOrDefault(emptyList())
            val en = LinkedHashMap<String, String>()
            val zh = LinkedHashMap<String, String>()
            for ((key, value) in pairs) {
                zh[value] = key
                if (key.length >= 2 && key.any { it in 'A'..'Z' || it in 'a'..'z' }) {
                    en.putIfAbsent(key, value)
                }
            }
            enToZh = en
            zhToEn = zh
            zhPrefixes = zh.entries
                .filter { it.key.length >= 2 }
                .sortedByDescending { it.key.length }
                .map { it.key to it.value }
            enPrefixes = en.entries
                .filter { it.key.length >= 2 }
                .sortedByDescending { it.key.length }
                .map { it.key to it.value }
            templates = pairs
                .filter { (k, v) -> k.split("%s").size == v.split("%s").size && k.contains("%s") }
                .map { (k, v) -> k to v }
                .sortedByDescending { it.second.replace("%s", "").length }
            templateReady = true
        }
    }

    fun t(text: String): String {
        if (text.isEmpty()) return text
        if (english) {
            zhToEn[text]?.let { return it }
            if (templateReady) for ((en, zh) in templates) {
                matchParts(zh.split("%s"), text)?.let { return fill(en, it) }
            }
            for ((zh, en) in zhPrefixes) {
                if (text.startsWith(zh)) return en + text.substring(zh.length)
            }
            return text
        }
        enToZh[text]?.let { return it }
        if (templateReady) for ((en, zh) in templates) {
            matchParts(en.split("%s"), text)?.let { return fill(zh, it) }
        }
        for ((en, zh) in enPrefixes) {
            if (text.startsWith(en)) return zh + text.substring(en.length)
        }
        return text
    }
}

/** 与 Material Text 同签名的本地化包装；设置/关于页替换 import 即可。 */
@Composable
internal fun Text(
    text: String,
    modifier: Modifier = Modifier,
    color: Color = Color.Unspecified,
    fontSize: TextUnit = TextUnit.Unspecified,
    fontStyle: FontStyle? = null,
    fontWeight: FontWeight? = null,
    fontFamily: FontFamily? = null,
    letterSpacing: TextUnit = TextUnit.Unspecified,
    textDecoration: TextDecoration? = null,
    textAlign: TextAlign? = null,
    lineHeight: TextUnit = TextUnit.Unspecified,
    overflow: TextOverflow = TextOverflow.Clip,
    softWrap: Boolean = true,
    maxLines: Int = Int.MAX_VALUE,
    onTextLayout: ((TextLayoutResult) -> Unit)? = null,
    style: TextStyle = LocalTextStyle.current,
) {
    MaterialText(
        text = UiLang.t(text),
        modifier = modifier,
        color = color,
        fontSize = fontSize,
        fontStyle = fontStyle,
        fontWeight = fontWeight,
        fontFamily = fontFamily,
        letterSpacing = letterSpacing,
        textDecoration = textDecoration,
        textAlign = textAlign,
        lineHeight = lineHeight,
        overflow = overflow,
        softWrap = softWrap,
        maxLines = maxLines,
        onTextLayout = onTextLayout,
        style = style,
    )
}

/** 设置窗、关于页顶部的中英文切换。 */
@Composable
internal fun LanguageRow(language: String, onChange: (String) -> Unit) {
    Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
        Text("Interface language", fontSize = 12.sp, modifier = Modifier.weight(1f))
        TextButton(onClick = { onChange("zh") }) {
            Text("Chinese", fontWeight = if (language != "en") FontWeight.Bold else null)
        }
        TextButton(onClick = { onChange("en") }) {
            Text("English", fontWeight = if (language == "en") FontWeight.Bold else null)
        }
    }
}
