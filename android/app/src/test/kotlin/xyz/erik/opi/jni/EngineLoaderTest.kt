// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.jni

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.IOException

/**
 * EngineLoader 纯 JVM 测试（A3/A4 模式：注入 FileOps/LoadApi 假实现，无 android.*）。
 * 对齐 flutter _loadLuna 规则：不存在或 size 不一致即重拷；I/O 失败或 load 失败均回退内置词库。
 */
class EngineLoaderTest {

    /** 假文件：asset 字节可控；existingSize 为 null 表示目标文件不存在。 */
    private class FakeFileOps(
        private val asset: ByteArray,
        existingSize: Long?,
    ) : EngineLoader.FileOps {
        private var size = existingSize
        var writeCalls = 0
        var written: ByteArray? = null

        override fun assetLength(): Long? = asset.size.toLong()

        override fun readAsset(): ByteArray = asset

        override fun existingSize(): Long? = size

        override fun write(bytes: ByteArray) {
            writeCalls++
            written = bytes
            size = bytes.size.toLong()
        }
    }

    /** 假引擎：记录 load 调用；ok=false 模拟坏路径（Rust load_or_fallback 语义）。 */
    private class FakeLoadApi(var ok: Boolean = true) : EngineLoader.LoadApi {
        val calls = mutableListOf<String?>()

        override fun load(path: String?): Boolean {
            calls += path
            return ok
        }
    }

    @Test
    fun missingFileTriggersCopyAndLoads() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeLoadApi()

        val ok = EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertTrue(ok)
        assertEquals(1, fileOps.writeCalls)
        assertEquals(listOf("/data/luna.opid"), api.calls)
    }

    @Test
    fun sizeMismatchTriggersRecopy() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = 10L) // 旧文件残留
        val api = FakeLoadApi()

        EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertEquals(1, fileOps.writeCalls)
        assertTrue(fileOps.written!!.contentEquals(byteArrayOf(1, 2, 3)))
    }

    @Test
    fun sameSizeSkipsCopy() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = 3L)
        val api = FakeLoadApi()

        EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertEquals(0, fileOps.writeCalls)
        assertEquals(listOf("/data/luna.opid"), api.calls)
    }

    @Test
    fun badPathFallsBackToBuiltinDict() {
        // load(path) 返回 false（坏路径/损坏）→ 回退 load(null) 内置 35 词词库
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeLoadApi(ok = false)

        val ok = EngineLoader.loadAsset(fileOps, api, "/bad/luna.opid")

        assertFalse(ok)
        assertEquals(listOf("/bad/luna.opid", null), api.calls)
    }

    @Test
    fun needsCopyRule() {
        assertTrue(EngineLoader.needsCopy(100, null))      // 不存在
        assertTrue(EngineLoader.needsCopy(100, 99))        // size 不一致
        assertFalse(EngineLoader.needsCopy(100, 100))      // 一致 → 跳过
    }

    @Test
    fun assetReadFailureFallsBackToBuiltinDict() {
        // 资产读取抛 IOException → 不得崩溃；回退 load(null) 内置 35 词词库并返回 false
        val fileOps = object : EngineLoader.FileOps {
            override fun assetLength(): Long? = 100L
            override fun readAsset(): ByteArray = throw IOException("asset missing")
            override fun existingSize(): Long? = null
            override fun write(bytes: ByteArray) {}
        }
        val api = FakeLoadApi()

        val ok = EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertFalse(ok)
        assertEquals(listOf(null), api.calls)
    }

    @Test
    fun ioFailureFallbackIsAlsoGuardedAgainstDeadLibrary() {
        // I/O 失败分支里的 api.load(null) 是回退调用，死 .so 时同样抛 Error：
        // 不护住会从 loadAsset 逃逸出去（崩在回退那一行，等于没修）。
        val fileOps = object : EngineLoader.FileOps {
            override fun assetLength(): Long? = 100L
            override fun readAsset(): ByteArray = throw IOException("asset missing")
            override fun existingSize(): Long? = null
            override fun write(bytes: ByteArray) {}
        }
        val api = DeadLibraryApi()

        val ok = EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertFalse(ok)
        assertEquals(listOf(null), api.calls)
    }

    /** 死 .so：OpiEngine 是 object，init 里 System.loadLibrary 失败后每次调用都抛 Error。 */
    private class DeadLibraryApi : EngineLoader.LoadApi {
        val calls = mutableListOf<String?>()

        override fun load(path: String?): Boolean {
            calls += path
            throw UnsatisfiedLinkError("libopi_ffi.so: ABI mismatch / missing")
        }
    }

    @Test
    fun nativeLibraryErrorFallsBackInsteadOfCrashing() {
        // so 缺失/ABI 不匹配 → UnsatisfiedLinkError 是 Error 而非 Exception：只 catch
        // Exception 兜不住，设置页 onCreate 直接崩。load 与随后的回退调用都要护住。
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = DeadLibraryApi()

        val ok = EngineLoader.loadAsset(fileOps, api, "/data/luna.opid")

        assertFalse(ok)
        assertEquals(listOf("/data/luna.opid", null), api.calls) // 仍尝试回退内置词库
    }

    /** 假 trad 加载器：记录调用与结果。 */
    private class FakeTradApi(var ok: Boolean = true) : EngineLoader.LoadTradApi {
        val calls = mutableListOf<String>()

        override fun loadTrad(path: String): Boolean {
            calls += path
            return ok
        }
    }

    @Test
    fun tradLoadsWhenAssetReady() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeTradApi()

        val ok = EngineLoader.loadTradAsset(fileOps, api, "/data/trad.opid")

        assertTrue(ok)
        assertEquals(1, fileOps.writeCalls)
        assertEquals(listOf("/data/trad.opid"), api.calls)
    }

    @Test
    fun tradFailureKeepsEngineUntouched() {
        // 坏路径 → false，且不得调用 load(null)（不回退内置，luna 主词典保持）
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeTradApi(ok = false)

        val ok = EngineLoader.loadTradAsset(fileOps, api, "/bad/trad.opid")

        assertFalse(ok)
        assertEquals(listOf("/bad/trad.opid"), api.calls)
    }

    /** 死 .so 的 trad 路径：loadTrad 同样只能抛 Error。 */
    private class DeadTradApi : EngineLoader.LoadTradApi {
        val calls = mutableListOf<String>()

        override fun loadTrad(path: String): Boolean {
            calls += path
            throw UnsatisfiedLinkError("libopi_ffi.so: ABI mismatch / missing")
        }
    }

    @Test
    fun tradNativeLibraryErrorReturnsFalseWithoutCrash() {
        // 生产入口 load(context) 紧接 luna 之后就调 trad：这里不护住，同一进程仍会崩。
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = DeadTradApi()

        val ok = EngineLoader.loadTradAsset(fileOps, api, "/data/trad.opid")

        assertFalse(ok)
        assertEquals(listOf("/data/trad.opid"), api.calls)
    }

    @Test
    fun tradAssetReadFailureSkipsLoadTrad() {
        val fileOps = object : EngineLoader.FileOps {
            override fun assetLength(): Long? = 100L
            override fun readAsset(): ByteArray = throw IOException("asset missing")
            override fun existingSize(): Long? = null
            override fun write(bytes: ByteArray) {}
        }
        val api = FakeTradApi()

        val ok = EngineLoader.loadTradAsset(fileOps, api, "/data/trad.opid")

        assertFalse(ok)
        assertTrue(api.calls.isEmpty())
    }

    // ---- 笔画词典（2026-10-09）：与 trad 逐条同构的三条 ----

    /** 假 stroke 加载器：记录调用与结果。 */
    private class FakeStrokeApi(var ok: Boolean = true) : EngineLoader.LoadStrokeApi {
        val calls = mutableListOf<String>()

        override fun loadStroke(path: String): Boolean {
            calls += path
            return ok
        }
    }

    @Test
    fun strokeLoadsWhenAssetReady() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeStrokeApi()

        val ok = EngineLoader.loadStrokeAsset(fileOps, api, "/data/stroke.opid")

        assertTrue(ok)
        assertEquals(listOf("/data/stroke.opid"), api.calls)
    }

    @Test
    fun strokeFailureKeepsEngineUntouched() {
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = FakeStrokeApi(ok = false)

        val ok = EngineLoader.loadStrokeAsset(fileOps, api, "/bad/stroke.opid")

        assertFalse(ok)
        assertEquals(listOf("/bad/stroke.opid"), api.calls)
    }

    @Test
    fun strokeNativeLibraryErrorReturnsFalseWithoutCrash() {
        // 生产入口 load(context) 紧接 trad 之后调它：这里不护住，同一进程仍会崩。
        val fileOps = FakeFileOps(byteArrayOf(1, 2, 3), existingSize = null)
        val api = object : EngineLoader.LoadStrokeApi {
            val calls = mutableListOf<String>()

            override fun loadStroke(path: String): Boolean {
                calls += path
                throw UnsatisfiedLinkError("libopi_ffi.so: ABI mismatch / missing")
            }
        }

        val ok = EngineLoader.loadStrokeAsset(fileOps, api, "/data/stroke.opid")

        assertFalse(ok)
        assertEquals(listOf("/data/stroke.opid"), api.calls)
    }

    /**
     * luna 只装一次（用户报障「打开输入法 app，再到其他 app 输入无反应」）：
     * 设置页与 IME 同进程共享 Rust 单例，第二次 `OpiEngine.load` 会把 9/14 键方案
     * 重置成全键盘 —— 必须跳过；失败（回退内置）则不置位，留给下次重试。
     */
    @Test
    fun lunaLoadGateSkipsSecondInstallAfterSuccess() {
        val gate = EngineLoader.LunaLoadGate()
        var calls = 0
        assertTrue(gate.run { calls++; true })
        assertTrue(gate.run { calls++; false })
        assertEquals(1, calls)
    }

    @Test
    fun lunaLoadGateRetriesAfterFailureThenCachesSuccess() {
        val gate = EngineLoader.LunaLoadGate()
        var calls = 0
        assertFalse(gate.run { calls++; false })
        assertTrue(gate.run { calls++; true })
        assertTrue(gate.run { calls++; false })
        assertEquals(2, calls)
    }
}
