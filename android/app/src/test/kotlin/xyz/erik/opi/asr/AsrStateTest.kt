// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** 语音状态机 / 权限门 / 结果校验的纯 JVM 门禁（Android 侧只负责喂事件）。 */
class AsrStateTest {

    @Test
    fun lifecycleReachesListeningTranscribingAndIdle() {
        var s = AsrUiState()
        s = reduce(s, AsrEvent.Start)
        assertEquals(AsrPhase.PREPARING, s.phase)
        s = reduce(s, AsrEvent.Ready)
        assertEquals(AsrPhase.LISTENING, s.phase)
        s = reduce(s, AsrEvent.Stop)
        assertEquals(AsrPhase.TRANSCRIBING, s.phase)
        s = reduce(s, AsrEvent.Final(accepted = true))
        assertEquals(AsrPhase.IDLE, s.phase)
    }

    @Test
    fun stopOnlyLeavesPreparingOrListening() {
        assertEquals(AsrPhase.IDLE, reduce(AsrUiState(), AsrEvent.Stop).phase)
        val error = AsrUiState(AsrPhase.ERROR, "x")
        assertEquals(AsrPhase.ERROR, reduce(error, AsrEvent.Stop).phase)
    }

    @Test
    fun levelOnlyMovesWhileListening() {
        var s = reduce(AsrUiState(), AsrEvent.Level(-10f))
        assertEquals(-60f, s.levelDb, 0.01f) // PREPARING 不响
        s = reduce(reduce(s, AsrEvent.Start), AsrEvent.Ready)
        s = reduce(s, AsrEvent.Level(-18.5f))
        assertEquals(-18.5f, s.levelDb, 0.01f)
        s = reduce(s, AsrEvent.Stop)
        s = reduce(s, AsrEvent.Level(-3f))
        assertEquals(-18.5f, s.levelDb, 0.01f) // 识别中音量条已隐藏
    }

    @Test
    fun failureMissingDeniedAndCancelCarryTheRightPhase() {
        val fail = reduce(AsrUiState(), AsrEvent.Fail("Microphone read failed"))
        assertEquals(AsrPhase.ERROR, fail.phase)
        assertEquals("Microphone read failed", fail.message)

        val missing = reduce(AsrUiState(), AsrEvent.Missing(whisper = true))
        assertEquals(AsrPhase.MODEL_MISSING, missing.phase)
        assertTrue(missing.whisper)

        val denied = reduce(AsrUiState(), AsrEvent.Denied)
        assertEquals(AsrPhase.PERMISSION_DENIED, denied.phase)
        assertTrue(denied.message.orEmpty().contains("Microphone"))

        assertEquals(AsrPhase.IDLE, reduce(fail, AsrEvent.Cancel).phase)
    }

    @Test
    fun gateChecksLibraryThenPermissionThenModel() {
        assertEquals(AsrGate.UNSUPPORTED, asrGate(false, false, false))
        assertEquals(AsrGate.NEED_PERMISSION, asrGate(true, false, false))
        assertEquals(AsrGate.MODEL_MISSING, asrGate(true, true, false))
        assertEquals(AsrGate.READY, asrGate(true, true, true))
    }

    @Test
    fun warmOnlyWhileNoSessionIsActive() {
        for (phase in listOf(AsrPhase.PREPARING, AsrPhase.LISTENING, AsrPhase.TRANSCRIBING)) {
            assertFalse("$phase 进行中不能换引擎", asrWarmAllowed(phase))
        }
        for (phase in listOf(
            AsrPhase.IDLE, AsrPhase.ERROR, AsrPhase.MODEL_MISSING, AsrPhase.PERMISSION_DENIED,
        )) {
            assertTrue("$phase 可以后台预热", asrWarmAllowed(phase))
        }
    }

    @Test
    fun commitTextTrimsAndRejectsBlankResults() {
        assertEquals("你好", asrCommitText("  你好 \n"))
        assertEquals(null, asrCommitText(""))
        assertEquals(null, asrCommitText("   "))
        assertEquals(null, asrCommitText(null))
    }

    @Test
    fun levelFractionIsClamped() {
        assertEquals(0f, asrLevelFraction(-120f), 0.001f)
        assertEquals(0f, asrLevelFraction(-60f), 0.001f)
        assertEquals(1f, asrLevelFraction(0f), 0.001f)
        assertEquals(1f, asrLevelFraction(12f), 0.001f)
        assertEquals(0.5f, asrLevelFraction(-30f), 0.001f)
    }

    @Test
    fun generationDropsLateResults() {
        val gen = AsrGeneration()
        val first = gen.begin()
        assertTrue(gen.isCurrent(first))
        val second = gen.begin()
        assertFalse("旧会话的 final 不能写进新编辑器", gen.isCurrent(first))
        assertTrue(gen.isCurrent(second))
        gen.invalidate()
        assertFalse(gen.isCurrent(second))
    }

    @Test
    fun modelCatalogHasPinnedSizesAndHashes() {
        assertEquals(2, AsrModels.packs.size)
        for (pack in AsrModels.packs) {
            assertTrue("${pack.id} 体积应大于 100MB", pack.bytes > 100L * 1024 * 1024)
            for (file in pack.files) {
                assertTrue("${file.path} 不是 https", file.url.startsWith("https://"))
                assertTrue("${file.path} 大小未固定", file.bytes > 0)
                assertTrue(
                    "${file.path} SHA-256 长度不对",
                    Regex("[0-9a-f]{64}").matches(file.sha256),
                )
            }
        }
        assertTrue(AsrModels.VAD_SHA256.matches(Regex("[0-9a-f]{64}")))
    }

    @Test
    fun engineSourceRejectsStaleSiteManifestAndMismatchedRelease() {
        fun remote(label: String, size: Long, sha: String) =
            RemoteEngine("https://site/$label.zip", "https://release/$label.zip", size, sha)
        val goodSha = "a".repeat(64)
        val oldSha = "b".repeat(64)
        val siteGood = remote("site", 100L, goodSha)
        val siteOld = remote("old", 90L, oldSha)
        val release = remote("release", 100L, goodSha)

        // 官网版本滞后（如 live 还停在 1.31.23）：不能用旧引擎，改走当前版本 Release。
        assertEquals(release, chooseEngineRemote(siteOld, "1.31.23", "1.31.27", release))
        // 官网版本一致但摘要与 Release 不符（半更新/旧包）：仍以 Release 为准。
        assertEquals(release, chooseEngineRemote(siteOld, "1.31.27", "1.31.27", release))
        // 官网版本一致且大小/摘要与 Release 一致：官网直连优先（更快）。
        assertEquals(siteGood, chooseEngineRemote(siteGood, "1.31.27", "1.31.27", release))
        // 官网版本一致但 Release 查询失败：允许官网兜底（仍是当前版本清单）。
        assertEquals(siteGood, chooseEngineRemote(siteGood, "1.31.27", "1.31.27", null))
        // 官网滞后且 Release 不可用：宁可返回 null 报错，也不能下载旧版坏引擎。
        assertEquals(null, chooseEngineRemote(siteOld, "1.31.23", "1.31.27", null))
        // v 前缀兼容。
        assertEquals(siteGood, chooseEngineRemote(siteGood, "v1.31.27", "1.31.27", release))
        assertTrue(sameVersion("v1.31.27", "1.31.27"))
        assertFalse(sameVersion(null, "1.31.27"))
        assertFalse(sameVersion("1.31.23", "1.31.27"))
    }
}
