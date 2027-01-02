// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import java.io.File
import java.nio.file.Files
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DictPackTest {
    @Test
    fun installedRequiresCurrentMarkerAndNonEmptyFiles() {
        val dir = Files.createTempDirectory("dict-pack-test").toFile()
        try {
            val files = listOf("luna.opid", "trad.opid")
            files.forEach { File(dir, it).writeText("x") }
            assertFalse("无包标识的旧文件必须触发重新下载", dictPackInstalledAt(dir, files, "1:a"))
            File(dir, DICT_PACK_MARKER).writeText("1:a\n")
            assertTrue(dictPackInstalledAt(dir, files, "1:a"))
            File(dir, DICT_PACK_MARKER).writeText("2:b")
            assertFalse("旧哈希包标识必须判为未安装", dictPackInstalledAt(dir, files, "1:a"))
            File(dir, DICT_PACK_MARKER).writeText("1:a")
            File(dir, "trad.opid").writeText("")
            assertFalse("空文件必须判为未安装", dictPackInstalledAt(dir, files, "1:a"))
        } finally {
            dir.deleteRecursively()
        }
    }
}
