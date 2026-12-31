// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import xyz.erik.opi.settings.SettingsActivity
import org.json.JSONObject
import java.util.concurrent.Executors

/**
 * 语音输入运行时：长按 → 权限/模型门 → 模型装载 → 录音 → 识别 → 上屏。
 *
 * 所有 native 调用与 AudioRecord 都在**单线程** [worker] 上，主线程只改
 * [request] / [uiState]；native 句柄因此不需要额外的跨线程约定。主线程换编辑器/
 * 收起键盘/销毁时 [onEditorChanged] 作废世代，迟到的 final 不会写进新输入框。
 *
 * 模型首次装载会阻塞工作线程（239MB int8 读盘 + ONNX 初始化），浮层保持
 * PREPARING；装载好的句柄跨会话缓存，停止录音不卸载。
 */
internal object AsrRuntime {
    private const val TAG = AsrNative.TAG
    private const val SAMPLE_RATE = 16_000
    private const val CHUNK_BYTES = 3_200 // 100ms PCM16 mono
    private const val FEED_RETRY_MS = 45_000L
    private const val FINISH_TIMEOUT_MS = 120_000L
    private const val POLL_MS = 30L
    private const val FALLBACK_EVENT_BYTES = 64 * 1024

    private enum class Request { IDLE, RUN, STOP, CANCEL }

    private class AsrFailure(message: String) : Exception(message)

    private sealed interface Polled {
        data object None : Polled
        data class Final(val text: String) : Polled
        data class Error(val message: String) : Polled
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor { r ->
        Thread(r, "opi-asr").apply { isDaemon = true }
    }
    private val generation = AsrGeneration()

    /** 只在主线程读写。 */
    private var appContext: Context? = null
    private var whisperPref: (() -> Boolean)? = null
    private var commit: ((String) -> Unit)? = null

    @Volatile
    private var request = Request.IDLE

    /** 只在 [worker] 上读写。 */
    private var handle = 0L
    private var loadedKey = ""
    /** 本次会话已经上屏的 VAD 段数；final 不再重复提交整段。 */
    private var segmentsSeen = 0
    private var focusRequest: AudioFocusRequest? = null
    private var eventBuf: ByteArray? = null

    var uiState by mutableStateOf(AsrUiState())
        private set

    /** 服务创建输入视图时接线；重复调用只换回调，不打断进行中的会话。 */
    fun attach(context: Context, whisper: () -> Boolean, commit: (String) -> Unit) {
        appContext = context.applicationContext
        whisperPref = whisper
        this.commit = commit
    }

    /**
     * 键盘显示/切换编辑器时后台预热当前语言引擎（幂等）。主线程只做轻判定，库加载与
     * 模型装载都在 [worker] 上；只读**已落地**的模型 —— 完整包解压仍留给首次长按，
     * 避免键盘弹出时做 239–358MB I/O。失败静默（只在日志留痕），第一次点话筒时
     * [start] 照常报错。
     */
    fun warm() {
        val context = appContext ?: return
        val whisper = whisperPref?.invoke() ?: return
        if (!AsrModels.abiSupported() || !asrWarmAllowed(uiState.phase)) return
        worker.execute {
            runCatching { warmEngine(context, whisper) }
                .onFailure { Log.w(TAG, "asr warm failed", it) }
        }
    }

    /** 只在 [worker] 上跑：前提是模型已就绪；同语言已装载直接返回。 */
    private fun warmEngine(context: Context, whisper: Boolean) {
        // 完整包先把随 APK 的引擎落一份到 filesDir：即使模型还没下/还没用过语音，
        // 之后换装普通/基础包也不会把引擎丢掉（旧实现只在 ensureModel 里做，太晚）。
        AsrEngine.persistBundled(context)
        val pack = AsrModels.selected(context, whisper)
        if (!AsrModels.packReady(context, pack)) return
        if (handle != 0L && loadedKey == "${pack.dir}|$whisper") return
        if (!AsrNative.ensureLoaded(context)) return
        ensureModel(context, gen = null, whisper = whisper)
    }

    fun start() {
        val context = appContext ?: return
        val whisper = whisperPref?.invoke() ?: false
        val gen = generation.begin()
        segmentsSeen = 0
        request = Request.RUN
        uiState = AsrUiState(AsrPhase.PREPARING, "Preparing on-device speech model…")
        // 引擎落盘 + dlopen + 模型门都挪到 worker：首次点话筒时主线程不再卡住（可 ANR）。
        worker.execute { prepareSession(context, gen, whisper) }
    }

    /** 只在 [worker] 上跑：引擎持久化/加载与权限/模型门；结果回主线程。 */
    private fun prepareSession(context: Context, gen: Int, whisper: Boolean) {
        val pack = AsrModels.selected(context, whisper)
        AsrEngine.persistBundled(context)
        if (!generation.isCurrent(gen)) return
        if (!AsrNative.ensureLoaded(context)) {
            val modelsReady = AsrModels.packReady(context, pack) || AsrBundled.ready(context, pack)
            val loadError = AsrNative.lastLoadError
            val message = when {
                loadError != null -> "Speech engine downloaded but failed to load: $loadError"
                modelsReady -> "Speech engine not downloaded (model is ready). Open Settings → Speech to download the engine, then retry."
                else -> "Speech engine not downloaded yet. Open Settings → Speech to download the engine and model, then retry."
            }
            main.post { if (generation.isCurrent(gen)) uiState = AsrUiState(AsrPhase.MODEL_MISSING, message) }
            return
        }
        val gate = asrGate(
            available = true,
            permissionGranted = micGranted(context),
            modelReady = AsrModels.packReady(context, pack) || AsrBundled.ready(context, pack),
        )
        when (gate) {
            AsrGate.UNSUPPORTED -> return
            AsrGate.NEED_PERMISSION -> main.post {
                if (!generation.isCurrent(gen)) return@post
                uiState = AsrUiState(AsrPhase.PERMISSION_DENIED, "Microphone permission is required for voice input")
                AsrPermissionActivity.start(context)
            }
            AsrGate.MODEL_MISSING -> main.post {
                if (generation.isCurrent(gen)) uiState = AsrUiState(AsrPhase.MODEL_MISSING, whisper = whisper)
            }
            AsrGate.READY -> if (generation.isCurrent(gen)) runSession(context, gen, whisper)
        }
    }

    /** 锁定录音 → 停止收音并等待 final。只对进行中的会话生效。 */
    fun stop() {
        if (uiState.phase != AsrPhase.PREPARING && uiState.phase != AsrPhase.LISTENING) return
        request = Request.STOP
        uiState = reduce(uiState, AsrEvent.Stop)
    }

    /** 取消（浮层按钮/换编辑器/收起键盘/销毁）：作废世代，迟到结果直接丢弃。 */
    fun onEditorChanged() {
        request = Request.CANCEL
        generation.invalidate()
        uiState = AsrUiState()
    }

    fun cancel() = onEditorChanged()

    fun detach() {
        onEditorChanged()
        appContext = null
        whisperPref = null
        commit = null
        // 排在进行中的会话之后：录音线程先退出，再卸载模型（约 240–360MB）。
        worker.execute { unloadModel() }
    }

    /** 权限 Activity 的结果。授予后不自动开录：用户再长按一次，避开生命周期竞态。 */
    fun onPermissionResult(granted: Boolean) {
        if (uiState.phase != AsrPhase.PERMISSION_DENIED) return
        uiState = reduce(uiState, if (granted) AsrEvent.Cancel else AsrEvent.Denied)
    }

    fun openSettings() {
        val context = appContext ?: return
        onEditorChanged()
        context.startActivity(
            Intent(context, SettingsActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    fun requestPermission() {
        appContext?.let { AsrPermissionActivity.start(it) }
    }

    private fun micGranted(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun runSession(context: Context, gen: Int, whisper: Boolean) {
        try {
            if (!generation.isCurrent(gen)) return
            if (!ensureModel(context, gen, whisper)) return
            if (!generation.isCurrent(gen)) return
            if (request != Request.RUN) {
                post(gen, AsrEvent.Cancel)
                return
            }
            val am = context.getSystemService(android.content.Context.AUDIO_SERVICE) as? AudioManager
            acquireAudioFocus(am)
            try {
                record(gen)
            } finally {
                abandonAudioFocus(am)
            }
        } catch (t: Throwable) {
            Log.w(TAG, "asr session failed", t)
            if (t is SecurityException) {
                post(gen, AsrEvent.Denied)
            } else {
                post(gen, AsrEvent.Fail(t.message ?: "Speech recognition failed"))
            }
        } finally {
            // 每个会话结束都回到 native 空闲态；final 已取出，清事件无副作用。
            if (handle != 0L) AsrNative.cancel(handle)
        }
    }

    /** 录音期间独占音频焦点：音乐/视频/播客会被系统暂停，停止录音后自动恢复。 */
    private fun acquireAudioFocus(am: AudioManager?) {
        if (am == null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build()
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener { }
                .build()
            am.requestAudioFocus(request)
            focusRequest = request
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                { },
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
            )
        }
    }

    private fun abandonAudioFocus(am: AudioManager?) {
        if (am == null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus {}
        }
    }

    /**
     * 返回 false = 已给出 MODEL_MISSING/ERROR 浮层，会话不再继续。
     * [gen] = null 是后台预热：不出浮层、也不解压完整包。
     */
    private fun ensureModel(context: Context, gen: Int?, whisper: Boolean): Boolean {
        // 完整包：先把随 APK 的引擎库持久化，升级普通包后它还在（见 AsrEngine.persistBundled）。
        AsrEngine.persistBundled(context)
        val pack = AsrModels.selected(context, whisper)
        if (!AsrModels.packReady(context, pack)) {
            if (gen == null || !AsrBundled.ready(context, pack)) {
                gen?.let { post(it, AsrEvent.Missing(whisper)) }
                return false
            }
            // 完整包：首次使用时从 assets 解压（239/358MB，浮层保持 PREPARING）。
            AsrBundled.install(context, pack)
            if (!AsrModels.packReady(context, pack)) {
                post(gen, AsrEvent.Missing(whisper))
                return false
            }
        }
        val key = "${pack.dir}|$whisper"
        if (handle != 0L && loadedKey != key) unloadModel()
        if (handle != 0L) return true

        val config = JSONObject()
            .put("models_dir", AsrModels.root(context).absolutePath)
            // Whisper 固定 en；默认包用 auto 让 SenseVoice 自己判中/英/粤。
            .put("language", if (whisper) "en" else "auto")
            // 下载时已逐文件校验 SHA-256；这里只让加载器查大小，避免每次长按
            // 对 239/358MB 重算哈希卡住 PREPARING。
            .put("verify_models", false)
            // 连续听写：VAD 最长 3 秒收一段，segment 事件逐段上屏；final 只收尾。
            .put("max_segment_ms", 3000)
            .put("num_threads", 2)
            .toString()
        val created = AsrNative.create(config)
        if (created == 0L) {
            val why = lastError(0L)
            gen?.let { post(it, AsrEvent.Fail(why.ifEmpty { "Failed to initialize speech model" })) }
            return false
        }
        val rc = AsrNative.loadModel(created)
        if (rc != 0) {
            val why = lastError(created)
            AsrNative.destroy(created)
            if (rc == AsrNative.ERR_MODEL) {
                gen?.let { post(it, AsrEvent.Missing(whisper)) }
            } else {
                gen?.let { post(it, AsrEvent.Fail(why.ifEmpty { "Model failed to load ($rc)" })) }
            }
            return false
        }
        handle = created
        loadedKey = key
        return true
    }

    private fun record(gen: Int) {
        val record = openRecorder()
        var started = false
        try {
            record.startRecording()
            started = true
            val rc = AsrNative.start(handle)
            if (rc != 0) throw AsrFailure(nativeMessage(rc))
            post(gen, AsrEvent.Ready)

            val pcm = ByteArray(CHUNK_BYTES)
            while (request == Request.RUN && generation.isCurrent(gen)) {
                val n = record.read(pcm, 0, pcm.size)
                if (n < 0) throw AsrFailure("Microphone read failed ($n)")
                if (n > 0) feed(pcm, n, gen)
                when (val e = drain(gen)) {
                    is Polled.Error -> throw AsrFailure(e.message)
                    else -> Unit
                }
            }
            if (!generation.isCurrent(gen) || request == Request.CANCEL) return
            if (request == Request.STOP) transcribe(gen)
        } finally {
            if (started) runCatching { record.stop() }
            record.release()
        }
    }

    /** native 队列 32 块；Whisper 解码慢时回压，不丢音频（读麦克风暂时停住）。 */
    private fun feed(pcm: ByteArray, n: Int, gen: Int) {
        val bytes = if (n == pcm.size) pcm else pcm.copyOf(n)
        val deadline = SystemClock.elapsedRealtime() + FEED_RETRY_MS
        while (true) {
            val rc = AsrNative.feedPcm(handle, bytes)
            if (rc == 0) return
            if (rc != AsrNative.ERR_BUSY) throw AsrFailure(nativeMessage(rc))
            if (request != Request.RUN || !generation.isCurrent(gen)) return
            if (SystemClock.elapsedRealtime() > deadline) {
                throw AsrFailure("Audio processing cannot keep up; shorten the recording")
            }
            Thread.sleep(20)
        }
    }

    private fun transcribe(gen: Int) {
        val rc = AsrNative.finish(handle)
        if (rc != 0) throw AsrFailure(nativeMessage(rc))
        val deadline = SystemClock.elapsedRealtime() + FINISH_TIMEOUT_MS
        while (generation.isCurrent(gen) && request != Request.CANCEL) {
            when (val e = drain(gen)) {
                is Polled.Final -> {
                    complete(gen, e.text)
                    return
                }
                is Polled.Error -> throw AsrFailure(e.message)
                Polled.None -> Unit
            }
            if (SystemClock.elapsedRealtime() > deadline) {
                throw AsrFailure("Recognition timed out; please retry")
            }
            Thread.sleep(POLL_MS)
        }
    }

    private fun complete(gen: Int, raw: String) {
        if (segmentsSeen > 0) {
            // 连续听写的各段已经在 segment 事件里提交，final 的整段文本只用于收尾。
            main.post {
                if (generation.isCurrent(gen)) uiState = reduce(uiState, AsrEvent.Final(true))
            }
            return
        }
        val text = asrCommitText(raw)
        if (text == null) {
            post(gen, AsrEvent.Fail("No speech detected; please retry"))
            return
        }
        main.post {
            if (!generation.isCurrent(gen)) return@post
            runCatching { commit?.invoke(text) }
                .onFailure { Log.w(TAG, "commit failed", it) }
            uiState = reduce(uiState, AsrEvent.Final(true))
        }
    }

    private fun drain(gen: Int): Polled {
        val buf = eventBuf ?: ByteArray(
            AsrNative.maxEventBytes().coerceAtLeast(FALLBACK_EVENT_BYTES),
        ).also { eventBuf = it }
        while (true) {
            val n = AsrNative.pollEvent(handle, buf)
            if (n == 0) return Polled.None
            if (n < 0) return Polled.Error("Event read failed ($n)")
            val event = try {
                JSONObject(String(buf, 0, n, Charsets.UTF_8))
            } catch (e: Exception) {
                return Polled.Error("Failed to parse event")
            }
            when (event.optString("type")) {
                "level" -> post(gen, AsrEvent.Level(event.optDouble("rms_db", -60.0).toFloat()))
                "segment" -> {
                    val text = asrCommitText(event.optString("text"))
                    if (text != null) {
                        segmentsSeen++
                        main.post {
                            if (generation.isCurrent(gen)) {
                                runCatching { commit?.invoke(text) }
                                    .onFailure { Log.w(TAG, "segment commit failed", it) }
                            }
                        }
                    }
                }
                "final" -> return Polled.Final(event.optString("text"))
                "error" -> return Polled.Error(
                    event.optString("message").ifEmpty { event.optString("code") },
                )
                else -> Unit // segment 只用于候选预览；最终文本走 final。
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun openRecorder(): AudioRecord {
        val min = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (min <= 0) throw AsrFailure("Microphone unavailable")
        val record = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            maxOf(min, CHUNK_BYTES * 8),
        )
        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            throw AsrFailure("Failed to initialize microphone")
        }
        return record
    }

    private fun post(gen: Int, event: AsrEvent) {
        main.post {
            if (!generation.isCurrent(gen)) return@post
            uiState = reduce(uiState, event)
        }
    }

    private fun nativeMessage(rc: Int): String =
        lastError(handle).ifEmpty { "Speech recognition failed ($rc)" }

    private fun lastError(handle: Long): String {
        val buf = eventBuf ?: ByteArray(FALLBACK_EVENT_BYTES).also { eventBuf = it }
        val n = AsrNative.lastError(handle, buf)
        return if (n > 0) String(buf, 0, n, Charsets.UTF_8) else ""
    }

    private fun unloadModel() {
        if (handle != 0L) {
            AsrNative.destroy(handle)
            handle = 0L
            loadedKey = ""
        }
    }
}
