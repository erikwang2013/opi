// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 内置词库首启种子（从 Dicts.kt 拆出守 500 行；语义与 Android `DictStore.seedBundled`、
//! fcitx5 `opiSeedBundledDict` 一字不差）。

package xyz.erik.opi.candidate

import java.nio.file.Files
import java.nio.file.Path

/**
 * 内置词库**首启种子**（2026-10-16，康熙字典「全发」）：把随包资源里的词库拷进目录
 * **一次** —— 之后它就是普通导入词库。与 Android `DictStore.seedBundled`、fcitx5
 * `opiSeedBundledDict` **语义一字不差**：标记 `.seeded-<name>` 门控（用户删过的不
 * 复活，与 [deleteDict] 对偶）；已有同名文件认账、不覆盖、打标记；[open] 返回 null
 * （资源没打进包）⇒ 不种**也不打标记**（下次进页还有机会）。返回 = 本次是否真的种下。
 */
internal fun seedBundledDict(name: String, dir: Path, open: () -> java.io.InputStream?): Boolean {
    val marker = dir.resolve(".seeded-$name")
    if (Files.exists(marker)) return false
    // 打不上标记只影响「下次还判一遍」，不拦种（种下的文件本身就是幂等判据的一部分）
    val mark = { try { Files.createFile(marker) } catch (_: Exception) { /* 见上 */ } }
    try {
        Files.createDirectories(dir)
    } catch (_: Exception) {
        return false
    }
    val target = dir.resolve("$name.tsv")
    if (Files.exists(target)) {
        mark()
        return false
    }
    val src = open() ?: return false
    // 先拷到同目录唯一临时文件，再 move 到目标：并发首启时双方都 pass 上面的检查，
    // 直接 copy 到 target 的后到者会在 catch 里删掉先到者刚拷好的文件（而先到者随后
    // 写 .seeded 标记 ⇒ 词库永久失踪）。move 已存在 → 视为别人先种好，绝不删 target。
    src.use { ins ->
        var tmp: Path? = null
        try {
            tmp = Files.createTempFile(dir, ".$name.", ".tmp")
            Files.copy(ins, tmp, java.nio.file.StandardCopyOption.REPLACE_EXISTING)
            return try {
                Files.move(tmp, target)
                mark()
                true
            } catch (_: java.nio.file.FileAlreadyExistsException) {
                mark()
                false
            }
        } catch (_: Exception) {
            return false
        } finally {
            tmp?.let { runCatching { Files.deleteIfExists(it) } }
        }
    }
}
