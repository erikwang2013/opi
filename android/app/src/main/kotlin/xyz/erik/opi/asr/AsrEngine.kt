// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import android.content.Context
import android.os.Build
import xyz.erik.opi.BuildConfig
import xyz.erik.opi.settings.OPI_VERSION_URL
import xyz.erik.opi.settings.httpGet
import xyz.erik.opi.settings.parseComponentJson
import java.io.File
import java.util.Locale

/**
 * 语音引擎原生库（2026-11-01 用户裁决）：只有完整包随 APK 提供；普通包/基础包
 * 在「设置 → 语音」按需下载。库来自本站稳定组件目录，逐个文件大小 + SHA-256
 * 由 `version.json` 的 `components.asr-engine-android-<abi>` 给出。
 */
internal object AsrEngine {
    /** 加载顺序 = 依赖顺序（c-api/主库按已加载模块的 basename 解析）。 */
    val LIBS = listOf(
        "libonnxruntime.so",
        "libsherpa-onnx-c-api.so",
        "libopi_asr.so",
        "libopi_asr_jni.so",
    )

    /** 下载前的展示值（压缩包约 8 MB）；真实大小以 version.json 为准。 */
    const val APPROX_BYTES = 8_000_000L

    /**
     * 引擎只有 64 位库。`SUPPORTED_ABIS` 是**设备**能力，不代表当前进程是 64 位：
     * 基础/普通包带 armeabi-v7a，32 位进程若按设备列表下载 arm64 库，`System.load`
     * 必然失败，界面却显示「已下载」。先按进程位宽过滤。
     */
    fun abi(): String? {
        if (!processIs64Bit()) return null
        return Build.SUPPORTED_ABIS.firstOrNull { it == "arm64-v8a" || it == "x86_64" }
    }

    private fun processIs64Bit(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            android.os.Process.is64Bit()
        } else {
            System.getProperty("os.arch").orEmpty().contains("64")
        }

    fun spec(): EngineSpec? {
        val abi = abi() ?: return null
        return EngineSpec(abi, "opi-asr-engine-android-$abi.zip")
    }

    fun root(context: Context): File? =
        spec()?.let { File(AsrModels.root(context), "engine/${it.abi}") }

    fun ready(context: Context): Boolean {
        val dir = root(context) ?: return false
        return LIBS.all { File(dir, it).length() > 0L }
    }

    /** 完整包装了引擎，不再需要下载。 */
    fun bundled(): Boolean = BuildConfig.ASR_ENGINE_BUNDLED

    /**
     * 完整包：把随 APK 的引擎库复制到普通包下载引擎的同一目录
     * （`filesDir/asr/engine/<abi>/`）。升级普通包后 APK 的原生库会消失，但这份副本
     * 留下 ⇒ 语音继续可用（2026-11-03 用户报障：完整包→普通包升级后模型还在、引擎没了，
     * 话筒却报「模型未下载」）。在 ASR 工作线程调用，幂等；`extractNativeLibs=false`
     * 时从 APK 的 `lib/<abi>/` 解出。
     */
    fun persistBundled(context: Context): Boolean {
        if (!bundled()) return false
        val dir = root(context) ?: return false
        if (ready(context)) return true
        val abi = abi() ?: return false
        return try {
            dir.mkdirs()
            val nativeDir = File(context.applicationInfo.nativeLibraryDir)
            val apk = File(context.applicationInfo.sourceDir)
            java.util.zip.ZipFile(apk).use { zip ->
                for (name in LIBS) {
                    val dst = File(dir, name)
                    if (dst.length() > 0L) continue
                    val part = File(dir, "$name.part")
                    val src = File(nativeDir, name)
                    if (src.isFile) {
                        src.copyTo(part, overwrite = true)
                    } else {
                        val entry = zip.getEntry("lib/$abi/$name") ?: return false
                        zip.getInputStream(entry).use { input ->
                            part.outputStream().use { input.copyTo(it) }
                        }
                    }
                    if (!part.renameTo(dst)) {
                        part.copyTo(dst, overwrite = true)
                        part.delete()
                    }
                    markExecutable(dst)
                }
            }
            ready(context)
        } catch (t: Throwable) {
            false
        }
    }

    /** 下载目录里的 .so 必须带执行位；旧版本下载的文件没有，加载前也要补。 */
    fun markExecutable(file: File) {
        if (!file.canExecute()) runCatching { file.setExecutable(true, false) }
        if (!file.canRead()) runCatching { file.setReadable(true, true) }
    }

    fun componentKey(): String? = spec()?.let { "asr-engine-android-${it.abi}" }

    fun mb(bytes: Long): String = String.format(Locale.ROOT, "%.0f MB", bytes / 1048576.0)

    /**
     * 从官网清单取组件地址/大小/SHA-256。清单不可用时**不猜**地址 —— 没有校验值
     * 的下载宁可不让下。
     */
    fun remoteSpec(): Result<RemoteEngine> = runCatching {
        val key = componentKey() ?: error("The speech engine is not supported on this device ABI")
        val text = httpGet(OPI_VERSION_URL, 8_000)
        val pkg = parseComponentJson(text, key) ?: error("Component list is missing $key")
        val sha = pkg.sha256 ?: error("Component list is missing SHA-256")
        val size = pkg.size ?: error("Component list is missing file size")
        val name = spec()?.zipName ?: error("The speech engine is not supported on this device ABI")
        val fallback = "https://github.com/erikwang2013/opi/releases/download/" +
            "v${BuildConfig.VERSION_NAME}/$name"
        RemoteEngine(pkg.url, fallback, size, sha)
    }

    /**
     * 站点组件损坏时的兜底：GitHub release 同名资产的 size/digest 是权威的。
     * 只在站点下载/解压失败后调用，避免每次下载都打 GitHub API。
     */
    fun releaseSpec(): RemoteEngine? = runCatching {
        val name = spec()?.zipName ?: return@runCatching null
        val text = httpGet(
            "https://api.github.com/repos/erikwang2013/opi/releases/tags/" +
                "v${BuildConfig.VERSION_NAME}",
            15_000,
        )
        val assets = org.json.JSONObject(text).optJSONArray("assets") ?: return@runCatching null
        for (i in 0 until assets.length()) {
            val asset = assets.optJSONObject(i) ?: continue
            if (asset.optString("name") != name) continue
            val url = asset.optString("browser_download_url")
            val size = asset.optLong("size", 0L)
            val digest = asset.optString("digest")
            if (!url.startsWith("https://") || size <= 0L || !digest.startsWith("sha256:")) {
                continue
            }
            val sha = digest.removePrefix("sha256:")
            if (sha.length != 64) continue
            return@runCatching RemoteEngine(url, url, size, sha)
        }
        null
    }.getOrNull()
}

internal data class EngineSpec(val abi: String, val zipName: String)

internal data class RemoteEngine(
    val url: String,
    val fallback: String,
    val size: Long,
    val sha256: String,
)
