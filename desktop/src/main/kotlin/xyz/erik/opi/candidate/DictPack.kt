// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.candidate

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URI
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.Paths
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.zip.ZipInputStream
import kotlin.concurrent.thread

/**
 * 基础包的可选词库包（2026-11-01 三档打包）：繁体、笔画、五笔 86/98、生僻字索引、
 * 康熙词库。解压到 `%LOCALAPPDATA%\opi`（Windows TSF）或 `$XDG_DATA_HOME/opi`
 * （Linux fcitx5），两张引擎都按既有 Type::Data / LocalAppData 路径查找。
 */
internal object DictPack {
    const val URL = "https://opi.erik.xyz/download/components/dicts/opi-dicts.zip"
    val FALLBACK: String
        get() = "https://github.com/erikwang2013/opi/releases/download/v$OPI_VERSION/" +
            "opi-dicts.zip"
    const val BYTES = 34_849_054L
    const val SHA256 = "4696f3b4247f9cbf1f3fbe8e02bb7eb827279c9feed177de005bdc9dc483e238"
    private const val MARKER = ".dicts-pack"
    private fun packId(): String = "$BYTES:$SHA256"

    val FILES = listOf(
        "luna.opid", "trad.opid", "stroke.opid", "wubi86.opid", "wubi98.opid",
        "rare_index.tsv", "kangxi.tsv",
    )

    sealed interface State {
        data object Idle : State
        data class Running(val received: Long, val total: Long) : State
        data object Done : State
        data class Failed(val message: String) : State
    }

    var state by mutableStateOf<State>(State.Idle)
        private set

    private val running = AtomicBoolean(false)

    fun installRoot(): Path = speechModelRoot().parent

    /** 用户目录里已装当前词库包（基础包下载后；旧包缺版本标识也算未装，会重新下载）。 */
    fun installed(): Boolean = installedAt(installRoot())

    internal fun installedAt(dir: Path): Boolean {
        if (!FILES.all {
                val f = dir.resolve(it)
                Files.isRegularFile(f) && Files.size(f) > 0L
            }
        ) {
            return false
        }
        val marker = dir.resolve(MARKER)
        return runCatching { Files.readString(marker).trim() == packId() }.getOrDefault(false)
    }

    /** 随包词库的候选目录（纯函数，顺序即优先级；单测钉住 XDG 顺位）。 */
    internal fun packagedCandidates(
        appPath: String? = System.getProperty("jpackage.app-path"),
        xdgDataHome: String? = System.getenv("XDG_DATA_HOME"),
        xdgDataDirs: String? = System.getenv("XDG_DATA_DIRS"),
        userHome: String? = System.getProperty("user.home"),
    ): List<Path> {
        val candidates = mutableListOf<Path>()
        appPath?.let {
            runCatching { Paths.get(it).parent }.getOrNull()?.let { p -> candidates.add(p) }
        }
        val xdg = xdgDataHome?.takeIf { it.isNotEmpty() }
            ?: Paths.get(userHome ?: ".", ".local", "share").toString()
        candidates.add(Paths.get(xdg, "opi"))
        // Nix 等把随包数据装在 profile 的 share/：XDG_DATA_DIRS 就是这类目录的查找路径。
        xdgDataDirs?.split(':')?.forEach { dir ->
            if (dir.isNotEmpty()) candidates.add(Paths.get(dir, "opi"))
        }
        candidates.add(Paths.get("/usr/share/opi"))
        candidates.add(Paths.get("/usr/local/share/opi"))
        return candidates
    }

    /** 普通/完整包随安装包或系统包提供（Windows app 目录 / Linux /usr/share/opi / XDG profile）。 */
    fun packaged(): Boolean =
        packagedCandidates().any { Files.isRegularFile(it.resolve("trad.opid")) }

    fun download() {
        if (!running.compareAndSet(false, true)) return
        if (installed()) {
            state = State.Done
            running.set(false)
            return
        }
        state = State.Running(0, BYTES)
        thread(name = "opi-dict-pack", isDaemon = true) {
            try {
                install()
                state = State.Done
            } catch (t: Throwable) {
                state = State.Failed(t.message ?: "Download failed")
            } finally {
                running.set(false)
            }
        }
    }

    private fun install() {
        val dir = installRoot()
        Files.createDirectories(dir)
        val zip = Files.createTempFile("opi-dicts-", ".zip").toFile()
        try {
            var lastError: Throwable? = null
            for (source in listOf(URL, FALLBACK)) {
                try {
                    downloadFile(source, zip)
                    if (sha256(zip) != SHA256) error("Dictionary package verification failed (SHA-256 mismatch)")
                    extract(zip, dir)
                    markInstalled(dir)
                    return
                } catch (t: Throwable) {
                    lastError = t
                }
            }
            throw lastError ?: IllegalStateException("Dictionary package download failed")
        } finally {
            zip.delete()
        }
    }

    private fun downloadFile(url: String, dest: File) {
        val conn = (URI(url).toURL().openConnection() as HttpURLConnection).apply {
            connectTimeout = 30_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            setRequestProperty("User-Agent", "OPI-Desktop")
        }
        try {
            val code = conn.responseCode
            if (code !in 200..299) error("Server returned HTTP $code")
            var received = 0L
            conn.inputStream.use { input ->
                FileOutputStream(dest).use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        received += n
                        if (received % (512 * 1024) < 64 * 1024) {
                            state = State.Running(received, BYTES)
                        }
                    }
                }
            }
            if (received != BYTES) error("Dictionary package size mismatch: $received, expected $BYTES")
        } finally {
            conn.disconnect()
        }
    }

    private fun extract(zip: File, dir: Path) {
        val allowed = FILES.toSet()
        val names = mutableSetOf<String>()
        // 先解到临时目录，全部校验齐了再逐个原子改名：中途失败不会留下截断的正式文件
        // （installed() 只看文件存在，半截文件会被当成已装好、download() 也拒绝重试）。
        val tmp = Files.createTempDirectory(dir, "dicts-extract-")
        try {
            ZipInputStream(zip.inputStream().buffered()).use { zin ->
                while (true) {
                    val entry = zin.nextEntry ?: break
                    val name = entry.name.substringAfterLast('/')
                    if (entry.isDirectory || name !in allowed || entry.name.contains("..")) {
                        zin.closeEntry()
                        continue
                    }
                    Files.copy(
                        zin,
                        tmp.resolve(name),
                        java.nio.file.StandardCopyOption.REPLACE_EXISTING,
                    )
                    names += name
                    zin.closeEntry()
                }
            }
            val missing = allowed - names
            if (missing.isNotEmpty()) error("Dictionary package is missing files: ${missing.joinToString()}")
            for (name in FILES) {
                val src = tmp.resolve(name)
                val dst = dir.resolve(name)
                try {
                    Files.move(
                        src,
                        dst,
                        java.nio.file.StandardCopyOption.REPLACE_EXISTING,
                        java.nio.file.StandardCopyOption.ATOMIC_MOVE,
                    )
                } catch (_: Exception) {
                    Files.move(src, dst, java.nio.file.StandardCopyOption.REPLACE_EXISTING)
                }
            }
        } finally {
            runCatching { tmp.toFile().deleteRecursively() }
        }
    }

    private fun markInstalled(dir: Path) {
        val tmp = dir.resolve("$MARKER.part")
        Files.writeString(tmp, packId())
        try {
            Files.move(
                tmp,
                dir.resolve(MARKER),
                java.nio.file.StandardCopyOption.REPLACE_EXISTING,
                java.nio.file.StandardCopyOption.ATOMIC_MOVE,
            )
        } catch (_: Exception) {
            Files.move(tmp, dir.resolve(MARKER), java.nio.file.StandardCopyOption.REPLACE_EXISTING)
        }
    }

    private fun sha256(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(256 * 1024)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
    }

    fun mb(bytes: Long): Int = ((bytes + 1048575) / 1048576).toInt()
}
