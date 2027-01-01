// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 语音引擎组件（2026-11-01 用户裁决；2027-01-01 改为**不随任何安装包内置**）：
//! 首次安装/升级后若用户还没装，软件会提示是否下载（不下载就不再打扰）；安装位置在
//! 用户模型目录的 `engine/` 下，升级不删；卸载时由安装器询问是否保留用户数据。
//! 组件清单（大小 + SHA-256）来自官网 `version.json`，下载整包校验通过后只解压
//! 四个库到 `engine/` 下。

package xyz.erik.opi.candidate

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.Path
import java.nio.file.StandardCopyOption
import java.nio.file.attribute.PosixFilePermissions
import java.security.MessageDigest
import java.util.zip.ZipInputStream

internal object SpeechEnginePack {
    sealed interface State {
        data object Idle : State
        data class Running(val received: Long, val total: Long) : State
        data object Done : State
        data class Failed(val message: String) : State
    }

    private val windows get() = isWindows()

    val libs: List<String>
        get() = if (windows) {
            listOf("opi_asr.dll", "sherpa-onnx-c-api.dll", "sherpa-onnx-cxx-api.dll", "onnxruntime.dll")
        } else {
            listOf("libopi_asr.so", "libsherpa-onnx-c-api.so", "libsherpa-onnx-cxx-api.so", "libonnxruntime.so")
        }

    /**
     * 引擎安装目录：始终在用户私有模型目录 `engine/` 下（Windows `%LOCALAPPDATA%\opi\models\engine`，
     * Linux/macOS `$XDG_DATA_HOME/opi/models/engine`）。**不放** `<install>\data`：Program Files
     * 下对 Users 可写的目录不能作为原生 DLL 加载来源（本地 DLL 劫持）。用户私有目录同样跨升级保留，
     * 卸载时随用户数据一并删除。
     */
    fun root(): Path = speechModelRoot().resolve("engine")

    /** 本版本是否已忽略「下载语音引擎」提示（选过 Not now 后不再打扰）。 */
    fun promptDismissed(): Boolean {
        if (promptDismissedOverride) return true
        val f = speechModelRoot().resolve("engine_prompt_version")
        return runCatching { Files.readString(f).trim() == OPI_VERSION }.getOrDefault(false)
    }

    /** 记录「本版本不再提示」；写失败下次仍会提示，不影响功能。 */
    fun dismissPrompt() {
        promptDismissedOverride = true
        runCatching {
            val f = speechModelRoot().resolve("engine_prompt_version")
            Files.createDirectories(f.parent)
            writeTextAtomically(f, OPI_VERSION)
        }
    }

    /** 测试/进程内去重：同一个设置窗会话里 Not now 后不再弹。 */
    @Volatile
    var promptDismissedOverride: Boolean = false

    fun key(): String? = when {
        windows -> "asr-engine-windows-x64"
        isLinuxX64() -> "asr-engine-linux-x86_64"
        else -> null
    }

    fun fileName(): String? = key()?.let { "opi-$it.zip" }

    fun supported(): Boolean = key() != null

    fun ready(): Boolean = libs.all { Files.isRegularFile(root().resolve(it)) && Files.size(root().resolve(it)) > 0L }

    fun approxMb(): Int = 8

    var state by mutableStateOf<State>(State.Idle)
        private set

    @Volatile
    private var running = false

    fun download() {
        if (running || ready()) return
        val key = key() ?: return
        val name = fileName() ?: return
        running = true
        state = State.Running(0, approxMb() * 1_048_576L)
        Thread({ runDownload(key, name) }, "opi-asr-engine-download").apply {
            isDaemon = true
            start()
        }
    }

    private data class ReleaseEngine(val url: String, val size: Long, val sha: String)

    /** GitHub release 上同名资产的权威大小/SHA；站点组件坏了时用它兜底。 */
    private fun releaseEngine(name: String): ReleaseEngine? {
        val text = httpGet(
            "https://api.github.com/repos/erikwang2013/opi/releases/tags/v$OPI_VERSION",
            15_000,
        ) ?: return null
        val root = parseLine(text) ?: return null
        val assets = (root["assets"] as? JVal.JArr)?.v ?: return null
        for (value in assets) {
            val asset = (value as? JVal.JObj)?.v ?: continue
            if ((asset["name"] as? JVal.JStr)?.v != name) continue
            val url = (asset["browser_download_url"] as? JVal.JStr)?.v
                ?.takeIf { it.startsWith("https://") } ?: continue
            val size = (asset["size"] as? JVal.JNum)?.v ?: continue
            val digest = (asset["digest"] as? JVal.JStr)?.v ?: continue
            val sha = digest.removePrefix("sha256:").takeIf {
                digest.startsWith("sha256:") && it.length == 64
            } ?: continue
            return ReleaseEngine(url, size, sha)
        }
        return null
    }

    private fun runDownload(key: String, name: String) {
        try {
            val text = httpGet(UPDATE_VERSION_URL)
                ?: throw IOException("Failed to read component list (network unavailable)")
            val pkg = parseComponent(text, key)
                ?: throw IOException(
                    UiLang.t("Component list is missing ") + key +
                        UiLang.t("; update the site manifest first"),
                )
            val sha = pkg.sha256 ?: throw IOException("Component list is missing SHA-256")
            val size = pkg.size ?: throw IOException("Component list is missing file size")
            state = State.Running(0, size)
            val tmpZip = Files.createTempFile("opi-asr-engine-", ".zip")
            try {
                try {
                    downloadVerified(pkg.url, tmpZip, size, sha)
                    install(tmpZip)
                } catch (site: Throwable) {
                    // 站点组件可能被截断/写坏：清单里的 SHA 与坏文件一致时，下载校验
                    // 会通过、解压才失败。此时改从 GitHub release 取同一版本的资产，
                    // 大小与 SHA 以 release API 的 asset digest 为准。
                    val release = releaseEngine(name) ?: throw site
                    downloadVerified(release.url, tmpZip, release.size, release.sha)
                    install(tmpZip)
                }
            } finally {
                Files.deleteIfExists(tmpZip)
            }
            state = State.Done
        } catch (t: Throwable) {
            state = State.Failed(t.message ?: t.javaClass.simpleName)
        } finally {
            running = false
        }
    }

    private fun downloadVerified(url: String, dest: Path, expected: Long, sha: String) {
        val conn = (URI(url).toURL().openConnection() as HttpURLConnection).apply {
            connectTimeout = 30_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            setRequestProperty("User-Agent", "opi/$OPI_VERSION")
        }
        try {
            if (conn.responseCode !in 200..299) throw IOException("Server returned HTTP ${conn.responseCode}")
            val digest = MessageDigest.getInstance("SHA-256")
            var received = 0L
            conn.inputStream.use { input ->
                FileOutputStream(dest.toFile()).buffered().use { output ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        digest.update(buf, 0, n)
                        output.write(buf, 0, n)
                        received += n
                        if (received > expected) throw IOException("File is too large")
                        state = State.Running(received, expected)
                    }
                }
            }
            if (received != expected) {
                throw IOException(UiLang.t("File size mismatch: ") + "$received / $expected")
            }
            val got = digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            if (!got.equals(sha, ignoreCase = true)) {
                throw IOException("SHA-256 verification failed")
            }
        } finally {
            conn.disconnect()
        }
    }

    private fun install(zip: Path) {
        val dest = root()
        val parent = dest.parent ?: throw IOException("Speech engine parent directory is missing")
        Files.createDirectories(parent)
        val parentReal = parent.toRealPath()
        if (Files.exists(dest, LinkOption.NOFOLLOW_LINKS)) {
            if (!Files.isDirectory(dest, LinkOption.NOFOLLOW_LINKS)) {
                throw IOException(UiLang.t("Speech engine path is not a regular directory"))
            }
            if (!dest.toRealPath().startsWith(parentReal)) {
                throw IOException(UiLang.t("Speech engine directory escapes the user data directory"))
            }
        }
        // 随机临时目录 + 仅删除自己创建的固定文件，不递归删除可能被替换/联接的目录。
        val tmp = Files.createTempDirectory(parent, "engine-")
        try {
            val allowed = libs.toSet()
            val found = mutableSetOf<String>()
            ZipInputStream(Files.newInputStream(zip)).use { zin ->
                while (true) {
                    val entry = zin.nextEntry ?: break
                    val name = entry.name.substringAfterLast('/')
                    if (entry.isDirectory || name !in allowed || entry.name.contains("..")) continue
                    val out = tmp.resolve(name)
                    Files.newOutputStream(out).buffered().use { zin.copyTo(it) }
                    if (Files.size(out) <= 0L) {
                        throw IOException(UiLang.t("Speech engine file is empty: ") + name)
                    }
                    runCatching {
                        Files.setPosixFilePermissions(out, PosixFilePermissions.fromString("rwx------"))
                    }
                    found += name
                }
            }
            if (found != allowed) {
                throw IOException(
                    UiLang.t("Speech engine package is incomplete; missing ") +
                        (allowed - found).joinToString(),
                )
            }
            Files.createDirectories(dest)
            if (!Files.isDirectory(dest, LinkOption.NOFOLLOW_LINKS) ||
                !dest.toRealPath().startsWith(parentReal)
            ) {
                throw IOException(UiLang.t("Speech engine directory escapes the user data directory"))
            }
            for (name in allowed) {
                val src = tmp.resolve(name)
                val out = dest.resolve(name)
                try {
                    Files.move(src, out, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
                } catch (_: Exception) {
                    Files.copy(src, out, StandardCopyOption.REPLACE_EXISTING)
                    Files.deleteIfExists(src)
                }
            }
            runCatching { Files.setPosixFilePermissions(dest, PosixFilePermissions.fromString("rwx------")) }
        } finally {
            for (name in libs) runCatching { Files.deleteIfExists(tmp.resolve(name)) }
            runCatching { Files.deleteIfExists(tmp) }
        }
    }
}

private fun isLinuxX64(): Boolean =
    !isWindows() && !System.getProperty("os.name").orEmpty().lowercase().contains("mac") &&
        System.getProperty("os.arch").orEmpty().let { it.contains("amd64") || it.contains("x86_64") }
