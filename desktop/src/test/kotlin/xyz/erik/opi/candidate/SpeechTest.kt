// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 语音输入纯逻辑门禁：语言路由、模型就绪判定、清单格式、状态机、事件解析、
//! AsrConfig JSON。全部不碰麦克风/网络/真库。

package xyz.erik.opi.candidate

import java.nio.file.Files
import java.nio.file.Paths
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SpeechTest {

    @Test
    fun `language routing picks whisper only for explicit english`() {
        // 用户口径：zh/auto/短英文默认 SenseVoice；只有明确选 English 才上 Whisper。
        assertEquals(SpeechEngine.SENSEVOICE, SpeechLanguage.AUTO.engine)
        assertEquals(SpeechEngine.SENSEVOICE, SpeechLanguage.ZH.engine)
        assertEquals(SpeechEngine.WHISPER, SpeechLanguage.EN.engine)
        assertEquals("auto", SpeechLanguage.fromValue(null).value)
        assertEquals("auto", SpeechLanguage.fromValue("fr").value)
        assertEquals("en", SpeechLanguage.fromValue("en").value)
        // Whisper 的短句限制必须出现在 UI 文案里（15 秒），不能只靠文档。
        assertTrue(SpeechLanguage.EN.label, SpeechLanguage.EN.label.contains("high accuracy"))
        assertTrue(SpeechEngine.WHISPER.detail, SpeechEngine.WHISPER.detail.contains("15 seconds"))
    }

    @Test
    fun `model sizes and hashes are pinned per engine`() {
        // 模型不进包，下载校验全靠这组常量；写错 = 用户下完 240 MB 才发现 SHA 不对。
        for (spec in SpeechEngine.entries.flatMap { it.requiredFiles() }) {
            assertTrue("${spec.name} 大小必须为正", spec.size > 0)
            assertEquals("${spec.name} SHA-256 长度", 64, spec.sha256.length)
            assertTrue(
                "${spec.name} SHA-256 含非十六进制字符",
                spec.sha256.all { it in "0123456789abcdef" },
            )
        }
        assertTrue(SpeechEngine.SENSEVOICE.requiredFiles().contains(VAD_FILE))
        assertTrue(SpeechEngine.WHISPER.requiredFiles().contains(VAD_FILE))
        assertEquals(SpeechEngine.SENSEVOICE.totalBytes(), SENSEVOICE_MODEL.files.sumOf { it.size } + VAD_FILE.size)
        assertEquals(SpeechEngine.WHISPER.totalBytes(), WHISPER_MODEL.files.sumOf { it.size } + VAD_FILE.size)
        // 两个引擎的模型文件不能同名（同一下载根下会互相覆盖）。
        val names = (SENSEVOICE_MODEL.files + WHISPER_MODEL.files).map { it.name }
        assertEquals(names.size, names.toSet().size)
    }

    @Test
    fun `model is not ready without manifest and exact-size files`() {
        val root = Files.createTempDirectory("opi-speech-model").toFile()
        try {
            val rootPath = root.toPath()
            for (engine in SpeechEngine.entries) {
                assertFalse("$engine 空目录不该就绪", modelReady(engine, rootPath))
            }
            // 只有清单、没有模型文件 ⇒ 不就绪（不是「有 manifest 就信」）。
            val dir = rootPath.resolve(SENSEVOICE_MODEL.dirName)
            Files.createDirectories(dir)
            Files.writeString(dir.resolve("manifest.json"), manifestJson(SENSEVOICE_MODEL.files))
            assertFalse(modelReady(SpeechEngine.SENSEVOICE, rootPath))
            // 文件名字对、大小不对（0 字节）⇒ 不就绪（modelReady 不哈希，Rust 会再验）。
            for (spec in SENSEVOICE_MODEL.files) {
                Files.write(dir.resolve(spec.name), ByteArray(1))
            }
            Files.createDirectories(rootPath.resolve("vad"))
            Files.write(vadPath(rootPath), ByteArray(1))
            assertFalse(modelReady(SpeechEngine.SENSEVOICE, rootPath))
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `exact-size model files are ready without a manifest`() {
        // 旧版本下载 / 完整包解压可能没写 manifest.json；文件齐全且大小一致就必须可用，
        // 否则用户会看到「本地明明有模型却提示未下载」。
        val root = Files.createTempDirectory("opi-speech-nomanifest").toFile()
        try {
            val rootPath = root.toPath()
            val dir = rootPath.resolve(SENSEVOICE_MODEL.dirName)
            Files.createDirectories(dir)
            for (spec in SENSEVOICE_MODEL.files) {
                java.io.RandomAccessFile(dir.resolve(spec.name).toFile(), "rw").use {
                    it.setLength(spec.size)
                }
            }
            Files.createDirectories(rootPath.resolve("vad"))
            java.io.RandomAccessFile(vadPath(rootPath).toFile(), "rw").use {
                it.setLength(VAD_FILE.size)
            }
            assertFalse(Files.exists(dir.resolve("manifest.json")))
            assertTrue(modelReady(SpeechEngine.SENSEVOICE, rootPath))
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `missing manifest is generated from exact-size files`() {
        // Rust 的加载器无条件读 manifest.json（verify_models=false 也读）；旧版本下载 /
        // 完整包解压可能只留下模型文件 ⇒ 加载前必须补写，否则「设置显示已下载，一按话筒
        // 就报模型加载失败」（2026-11-03 桌面端 Whisper 实测 rc=-3）。
        val root = Files.createTempDirectory("opi-speech-manifest").toFile()
        try {
            val rootPath = root.toPath()
            for (engine in listOf(SpeechEngine.SENSEVOICE, SpeechEngine.WHISPER)) {
                val dir = engine.dir(rootPath)
                Files.createDirectories(dir)
                for (spec in engine.model().files) {
                    java.io.RandomAccessFile(dir.resolve(spec.name).toFile(), "rw").use { it.setLength(spec.size) }
                }
                assertFalse(Files.exists(dir.resolve("manifest.json")))
                ensureModelManifest(engine, rootPath)
                val obj = parseLine(Files.readString(dir.resolve("manifest.json"))) ?: error("manifest 不是 JSON")
                assertEquals(1L, (obj["version"] as JVal.JNum).v)
                val files = (obj["files"] as JVal.JArr).v.map { (it as JVal.JObj).v }
                assertEquals(engine.model().files.map { it.name }, files.map { (it["path"] as JVal.JStr).v })
                assertEquals(engine.model().files.map { it.role }, files.map { (it["role"] as JVal.JStr).v })
            }
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `bundled models extract with a generated manifest`() {
        // 只在完整包（资源里有 /asr）下跑；普通包跳过。
        org.junit.Assume.assumeTrue("非完整包，无内置模型", bundledJar())
        val root = Files.createTempDirectory("opi-speech-bundled").toFile()
        try {
            val result = ensureBundledModels(root.toPath(), SpeechEngine.SENSEVOICE)
            assertEquals(ModelPrep.Ready, result)
            assertTrue(modelReady(SpeechEngine.SENSEVOICE, root.toPath()))
            // 关键回归：JAR 里没有 manifest.json，必须由代码生成。
            assertTrue(Files.isRegularFile(SENSEVOICE_MODEL.engine.dir(root.toPath()).resolve("manifest.json")))
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `bundled model extraction is cancellable`() {
        org.junit.Assume.assumeTrue("非完整包，无内置模型", bundledJar())
        val root = Files.createTempDirectory("opi-speech-cancel").toFile()
        try {
            val result = ensureBundledModels(
                root.toPath(), SpeechEngine.SENSEVOICE, isCancelled = { true },
            )
            assertEquals(ModelPrep.Cancelled, result)
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `manifest json matches the rust schema`() {
        val obj = parseLine(manifestJson(SENSEVOICE_MODEL.files))
            ?: error("manifest 不是 JSON：${manifestJson(SENSEVOICE_MODEL.files)}")
        assertEquals(1L, (obj["version"] as JVal.JNum).v)
        val files = (obj["files"] as JVal.JArr).v.map { (it as JVal.JObj).v }
        assertEquals(SENSEVOICE_MODEL.files.size, files.size)
        val model = files[0]
        assertEquals("model.int8.onnx", (model["path"] as JVal.JStr).v)
        assertEquals(239_233_841L, (model["size"] as JVal.JNum).v)
        assertEquals(64, (model["sha256"] as JVal.JStr).v.length)
        assertEquals("model", (model["role"] as JVal.JStr).v)
        // VAD 直接按路径打开，不应混进模型清单。
        assertTrue(files.none { (it["path"] as JVal.JStr).v == VAD_FILE.name })
    }

    @Test
    fun `speech model root is private and platform specific`() {
        assertEquals(
            Paths.get("/xdg", "opi", "models"),
            speechModelRoot(windows = false, localAppData = null, xdgDataHome = "/xdg", home = "/home/u"),
        )
        assertEquals(
            Paths.get("/home/u", ".local", "share", "opi", "models"),
            speechModelRoot(windows = false, localAppData = null, xdgDataHome = "", home = "/home/u"),
        )
        val win = speechModelRoot(
            windows = true, localAppData = "C:\\Users\\u\\AppData\\Local",
            xdgDataHome = null, home = null,
        )
        assertEquals("models", win.fileName.toString())
        assertEquals("opi", win.parent.fileName.toString())
    }

    @Test
    fun `status bar and virtual keyboard prewarm speech without per-frame calls`() {
        val root = Paths.get("src/main/kotlin/xyz/erik/opi/candidate")
        val status = Files.readString(root.resolve("StatusBar.kt"))
        // 预热必须挂在按值触发的 LaunchedEffect 里（键含 im），不能直接写在组合体里；
        // 1s 轮询的重复重组因此不会反复投递 Warm。
        assertTrue(
            "状态栏缺少「切回 opi 时预热」的 LaunchedEffect",
            Regex("""LaunchedEffect\([^)]*imeState\.im[^)]*\)\s*\{[^}]*SpeechHost\.warm\(\)""")
                .containsMatchIn(status),
        )
        val vk = Files.readString(root.resolve("VirtualKeyboard.kt"))
        assertTrue(
            "虚拟键盘显示时没有预热语音引擎",
            vk.contains("LaunchedEffect(Unit) { SpeechHost.warm() }"),
        )
    }

    @Test
    fun `state machine only accepts transitions from the expected phase`() {
        assertEquals(SpeechPhase.PREPARING, nextSpeechPhase(SpeechPhase.IDLE, SpeechTransition.START))
        assertEquals(SpeechPhase.PREPARING, nextSpeechPhase(SpeechPhase.ERROR, SpeechTransition.START))
        assertEquals(SpeechPhase.RECORDING, nextSpeechPhase(SpeechPhase.PREPARING, SpeechTransition.READY))
        assertEquals(SpeechPhase.RECOGNIZING, nextSpeechPhase(SpeechPhase.RECORDING, SpeechTransition.STOP))
        assertEquals(SpeechPhase.DONE, nextSpeechPhase(SpeechPhase.RECOGNIZING, SpeechTransition.FINAL))
        assertEquals(SpeechPhase.ERROR, nextSpeechPhase(SpeechPhase.DONE, SpeechTransition.FAIL))
        assertEquals(SpeechPhase.IDLE, nextSpeechPhase(SpeechPhase.ERROR, SpeechTransition.CANCEL))
        assertEquals(SpeechPhase.IDLE, nextSpeechPhase(SpeechPhase.DONE, SpeechTransition.DISMISS))
        // 迟到/错位的转移不改档：取消后的 final 不能把浮层重新点亮成「完成」。
        assertEquals(SpeechPhase.IDLE, nextSpeechPhase(SpeechPhase.IDLE, SpeechTransition.READY))
        assertEquals(SpeechPhase.IDLE, nextSpeechPhase(SpeechPhase.IDLE, SpeechTransition.FINAL))
        assertEquals(SpeechPhase.PREPARING, nextSpeechPhase(SpeechPhase.PREPARING, SpeechTransition.STOP))
        assertEquals(SpeechPhase.RECORDING, nextSpeechPhase(SpeechPhase.RECORDING, SpeechTransition.READY))
    }

    @Test
    fun `event parsing handles level floats and text fallbacks`() {
        assertEquals("level", eventType("""{"type":"level","rms_db":-30.0}"""))
        assertEquals("final", eventType("""{"type" : "final", "text":"你好"}"""))
        assertNull(eventType("""{"text":"no type"}"""))
        assertNull(eventType("not json"))
        // rms_db -60..0 → 0..1，超界夹住。
        assertEquals(0.5f, eventLevel("""{"type":"level","rms_db":-30}""") ?: -1f, 0.0001f)
        assertEquals(0f, eventLevel("""{"type":"level","rms_db":-60}""") ?: -1f, 0.0001f)
        assertEquals(1f, eventLevel("""{"type":"level","rms_db":0}""") ?: -1f, 0.0001f)
        assertEquals(0f, eventLevel("""{"type":"level","rms_db":-99}""") ?: -1f, 0.0001f)
        assertNull(eventLevel("""{"type":"level"}"""))
        // 正文走 parseLine（转义的中文/引号都还原），error 兼容 message 字段。
        assertEquals("你好", eventText("""{"type":"final","text":"你好"}"""))
        assertEquals("a\"b", eventText("""{"type":"final","text":"a\"b"}"""))
        assertEquals("模型文件缺失", eventText("""{"type":"error","message":"模型文件缺失"}"""))
        assertNull(eventText("not json"))
        assertNull(eventText("""{"type":"final"}"""))
    }

    @Test
    fun `stop retries only text that was not committed`() {
        // 全部段成功：final 只是汇总展示，不能再提交一遍（会重复）。
        assertEquals("", speechRetryText("", 2, "你好世界"))
        // 全部段失败：把失败段整体重试一次。
        assertEquals("你好世界", speechRetryText("你好世界", 0, "你好世界"))
        // 部分失败：只补失败的段，不重复已成功的。
        assertEquals("世界", speechRetryText("世界", 1, "你好世界"))
        // 没有段事件（极短语音）：final 必须提交。
        assertEquals("你好", speechRetryText("", 0, "你好"))
    }

    @Test
    fun `asr config json carries absolute model paths and language`() {
        val root = Paths.get("/tmp/模型")
        val cfg = parseLine(asrConfigJson(root, SpeechLanguage.EN)) ?: error("AsrConfig 不是 JSON")
        assertEquals("/tmp/模型", (cfg["models_dir"] as JVal.JStr).v)
        assertEquals("sensevoice", (cfg["sense_voice_dir"] as JVal.JStr).v)
        assertEquals("whisper-small.en", (cfg["whisper_dir"] as JVal.JStr).v)
        assertEquals("vad/silero_vad.onnx", (cfg["vad_model"] as JVal.JStr).v)
        assertEquals("en", (cfg["language"] as JVal.JStr).v)
        assertEquals(2L, (cfg["num_threads"] as JVal.JNum).v)
        // 下载时已逐文件校验 SHA-256；每次加载别再全量哈希 239/358MB。
        assertEquals(JVal.JBool(false), cfg["verify_models"])
        // 连续听写：VAD 每 3 秒收一段，segment 事件随段上屏。
        assertEquals(3000L, (cfg["max_segment_ms"] as JVal.JNum).v)
        assertEquals("zh", (parseLine(asrConfigJson(root, SpeechLanguage.ZH))!!["language"] as JVal.JStr).v)
        assertEquals("auto", (parseLine(asrConfigJson(root, SpeechLanguage.AUTO))!!["language"] as JVal.JStr).v)
    }
}
