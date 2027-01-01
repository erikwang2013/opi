// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 版本检测的**纯函数**契约（2026-10-22）：解析 `version.json` / 首页 JSON-LD、
 * 语义化数字比较。不联网 —— 网络出口 `fetchLatestVersion()` 只能在真机上验。
 */
class VersionCheckTest {

    @Test
    fun parsesVersionJson() {
        assertEquals(
            "1.22.0",
            parseVersionJson("""{"version":"1.22.0","download":"https://opi.erik.xyz/download"}"""),
        )
        assertEquals("1.22.0", parseVersionJson("""{ "version" : " 1.22.0 " }"""))
        assertNull("没有 version 字段", parseVersionJson("""{"download":"x"}"""))
        assertNull("空串", parseVersionJson(""))
    }

    @Test
    fun fallsBackToJsonLdSoftwareVersion() {
        val html = """
            <html><head>
            <script type="application/ld+json">
            {"@context":"https://schema.org","@type":"SoftwareApplication",
             "name":"opi","softwareVersion":"1.22.0"}
            </script></head></html>
        """.trimIndent()
        assertEquals("1.22.0", parseJsonLdVersion(html))
        assertNull("没有 softwareVersion", parseJsonLdVersion("<html></html>"))
    }

    @Test
    fun releaseJsonParsesAndroidPackages() {
        val sha = "a".repeat(64)
        val text = """{
          "version":"1.27.0",
          "download":"https://opi.erik.xyz/download",
          "packages":{
            "android":{
              "full":{"url":"https://opi.erik.xyz/download/opi-1.27.0-android.apk","sha256":"$sha","size":123},
              "hot":{"url":"https://opi.erik.xyz/download/opi-1.27.0-hot.zip"}
            },
            "windows-x64":{"full":{"url":"https://x/setup.exe"}}
          }
        }"""
        val r = parseReleaseJson(text)
        assertEquals("1.27.0", r?.version)
        assertEquals("https://opi.erik.xyz/download/opi-1.27.0-android.apk", r?.full?.url)
        assertEquals(sha, r?.full?.sha256)
        assertEquals(123L, r?.full?.size)
        assertNull("缺 sha 的条目必须丢弃", r?.hot)
        assertNull("http 条目必须丢弃", parseReleaseJson("""{"version":"1.27.0","packages":{"android":{"full":{"url":"http://evil/x"}}}}""")?.full)
    }

    @Test
    fun releaseJsonExposesAllThreeTiers() {
        val sha = "b".repeat(64)
        val text = """{
          "version":"1.31.0",
          "packages":{"android":{
            "full":{"url":"https://opi.erik.xyz/download/full.apk","sha256":"$sha"},
            "normal":{"url":"https://opi.erik.xyz/download/normal.apk","sha256":"$sha"},
            "basic":{"url":"https://opi.erik.xyz/download/basic.apk","sha256":"$sha"}
          }}
        }"""
        val r = parseReleaseJson(text)
        assertEquals("https://opi.erik.xyz/download/full.apk", r?.full?.url)
        assertEquals("https://opi.erik.xyz/download/normal.apk", r?.normal?.url)
        assertEquals("https://opi.erik.xyz/download/basic.apk", r?.basic?.url)
    }

    @Test
    fun jsonObjectAtBalancesBracesAndIgnoresStrings() {
        val text = """{"outer":{"name":"a}b{c","inner":{"x":1}}}"""
        assertEquals("""{"name":"a}b{c","inner":{"x":1}}""", jsonObjectAt(text, "outer"))
    }

    @Test
    fun downloadFileNamesAreSafe() {
        assertEquals(
            "opi-1.27.0-android-universal.apk",
            downloadFileName(
                "https://opi.erik.xyz/download/opi-1.27.0-android-universal.apk?x=1",
                "1.27.0",
                UpdatePackageKind.FULL,
            ),
        )
        assertTrue(
            downloadFileName("https://opi.erik.xyz/download/", "1.27.0", UpdatePackageKind.HOT).endsWith(".zip"),
        )
    }

    @Test
    fun comparesVersionsNumericallySegmentBySegment() {
        // 字符串比较会把 1.21.10 判成更小 —— 这条是数字比较的判据。
        assertEquals(1, compareVersions("1.21.10", "1.21.2"))
        assertEquals(-1, compareVersions("1.21.2", "1.21.10"))
        assertEquals(0, compareVersions("1.22", "1.22.0"))
        assertEquals(0, compareVersions("v1.22.0", "1.22.0"))
        assertEquals(1, compareVersions("2.0", "1.99.99"))
    }

    @Test
    fun invalidVersionsNeverLookNewer() {
        assertNull(compareVersions("", "1.22.0"))
        assertNull(compareVersions("1.22.0-beta", "1.22.0"))
        assertNull(compareVersions("latest", "1.22.0"))
        assertFalse(isNewerVersion("latest", "1.22.0"))
        assertFalse(isNewerVersion("1.22.0", "1.22.0"))
        assertTrue(isNewerVersion("1.22.1", "1.22.0"))
    }

    @Test
    fun duplicateFullAliasIsNotShownTwice() {
        val pkg = UpdatePackage("https://opi.erik.xyz/download/x.apk", "a".repeat(64), 123)
        assertNull("full 与 normal 同一产物时只留 normal", distinctFull(pkg, pkg))
        val older = UpdatePackage("https://opi.erik.xyz/download/x-full.apk", "b".repeat(64), 456)
        assertEquals(older, distinctFull(older, pkg))
        assertNull("normal 单独存在时 full 不重复展示", distinctFull(null, pkg))
        
    }
}
