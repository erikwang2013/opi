// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.widget.Toast
import xyz.erik.opi.i18n.UiLang
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.zip.ZipInputStream

/**
 * 语音引擎下载（2027-01-01 起三档都不内置引擎，首次安装/升级后提示或设置页按需下载）。
 *
 * 组件地址、大小、SHA-256 都来自官网 `version.json`；下载后先整包校验，再只解压
 * [AsrEngine.LIBS] 四个库到 `filesDir/asr/engine/<abi>/`，最后尝试动态加载。
 */
internal object AsrEngineDownloader {
    private const val TAG = "OpiAsr"

    sealed interface State {
        data object Idle : State
        data class Running(val received: Long, val total: Long) : State
        data object Done : State
        data class Failed(val message: String) : State
    }

    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val running = AtomicBoolean(false)

    @Volatile
    private var lastProgressAt = 0L

    var state by mutableStateOf<State>(State.Idle)
        private set

    fun download(context: Context) {
        if (!running.compareAndSet(false, true)) return
        val app = context.applicationContext
        if (AsrEngine.ready(app)) {
            state = State.Done
            running.set(false)
            return
        }
        state = State.Running(0, AsrEngine.APPROX_BYTES)
        scope.launch {
            try {
                install(app)
                main.post {
                    state = State.Done
                    running.set(false)
                    Toast.makeText(app, UiLang.t("Speech engine downloaded"), Toast.LENGTH_SHORT).show()
                }
            } catch (t: Throwable) {
                Log.w(TAG, "ASR engine download failed", t)
                val msg = t.message ?: "Download failed"
                main.post {
                    state = State.Failed(msg)
                    running.set(false)
                    Toast.makeText(app, UiLang.t("Download failed: ") + UiLang.t(msg), Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    private fun install(context: Context) {
        val remote = AsrEngine.remoteSpec().getOrElse {
            throw IOException("Cannot get speech engine manifest: ${it.message ?: "Network unavailable"}")
        }
        main.post { state = State.Running(0, remote.size) }
        val zip = File(context.cacheDir, "opi-asr-engine-${AsrEngine.abi()}.zip")
        try {
            try {
                downloadFile(remote.url, zip, remote.size, remote.sha256)
                extract(context, zip)
                verifyLoaded(context)
            } catch (site: Throwable) {
                // 站点组件可能被截断/写坏：清单 SHA 与坏文件一致时下载会过、解压才失败。
                // 此时按 GitHub release 资产的 size/digest 重新下载（权威校验值）。
                val release = AsrEngine.releaseSpec()
                if (release != null) {
                    downloadFile(release.url, zip, release.size, release.sha256)
                } else {
                    downloadFile(remote.fallback, zip, remote.size, remote.sha256)
                }
                extract(context, zip)
                verifyLoaded(context)
            }
        } finally {
            zip.delete()
        }
        main.post { state = State.Running(remote.size, remote.size) }
    }

    /** 解压后必须实际 dlopen 成功才写格式标记；失败清掉新目录，避免设置页显示「已就绪」。 */
    private fun verifyLoaded(context: Context) {
        if (!AsrNative.loadDownloaded(context)) {
            val why = AsrNative.lastLoadError ?: "unknown"
            AsrEngine.root(context)?.deleteRecursively()
            throw IOException(UiLang.t("Speech engine failed to load: ") + why)
        }
        val dest = AsrEngine.root(context)
            ?: throw IOException(UiLang.t("The speech engine is not supported on this device ABI"))
        AsrEngine.writeFormat(dest)
        AsrEngine.cleanupLegacy(context)
    }

    private fun downloadFile(url: String, dest: File, expectedBytes: Long, expectedSha256: String) {
        dest.parentFile?.mkdirs()
        val part = File(dest.parentFile, dest.name + ".part")
        part.delete()
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 30_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            useCaches = false
            setRequestProperty("User-Agent", "OPI-Android")
        }
        try {
            val code = conn.responseCode
            if (code !in 200..299) throw IOException("Server returned HTTP $code")
            val declared = conn.contentLength
            if (declared > 0 && declared.toLong() != expectedBytes) {
                throw IOException("File size mismatch: server $declared, expected $expectedBytes")
            }
            val digest = MessageDigest.getInstance("SHA-256")
            var received = 0L
            conn.inputStream.use { input ->
                part.outputStream().buffered().use { output ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        digest.update(buf, 0, n)
                        output.write(buf, 0, n)
                        received += n
                        if (received > expectedBytes) throw IOException("File too large")
                        publish(received, expectedBytes)
                    }
                }
            }
            if (received != expectedBytes) {
                throw IOException("File size mismatch: downloaded $received, expected $expectedBytes")
            }
            val got = digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            if (!got.equals(expectedSha256, ignoreCase = true)) {
                throw IOException("SHA-256 verification failed")
            }
            if (!part.renameTo(dest)) {
                dest.delete()
                if (!part.renameTo(dest)) {
                    part.copyTo(dest, overwrite = true)
                    part.delete()
                }
            }
        } finally {
            conn.disconnect()
            if (part.exists()) part.delete()
        }
    }

    private fun extract(context: Context, zip: File) {
        val dest = AsrEngine.root(context) ?: throw IOException("The speech engine is not supported on this device ABI")
        val tmp = File(dest.parentFile, dest.name + ".tmp")
        tmp.deleteRecursively()
        tmp.mkdirs()
        val allowed = AsrEngine.LIBS.toSet()
        val found = mutableSetOf<String>()
        ZipInputStream(zip.inputStream().buffered()).use { zin ->
            while (true) {
                val entry = zin.nextEntry ?: break
                val name = entry.name.substringAfterLast('/')
                if (entry.isDirectory || name !in allowed || entry.name.contains("..")) continue
                val out = File(tmp, name)
                out.outputStream().buffered().use { zin.copyTo(it) }
                if (out.length() <= 0L) throw IOException("Speech engine file is empty: $name")
                AsrEngine.markExecutable(out)
                found += name
            }
        }
        if (found != allowed) {
            tmp.deleteRecursively()
            throw IOException("Speech engine package is incomplete; missing ${(allowed - found).joinToString()}")
        }
        dest.deleteRecursively()
        dest.parentFile?.mkdirs()
        if (!tmp.renameTo(dest)) {
            tmp.copyRecursively(dest, overwrite = true)
            tmp.deleteRecursively()
        }
    }

    private fun publish(received: Long, total: Long) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastProgressAt < 300) return
        lastProgressAt = now
        main.post { state = State.Running(received, total) }
    }
}
