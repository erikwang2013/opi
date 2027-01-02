// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import android.content.Context
import android.os.Build
import xyz.erik.opi.BuildConfig
import xyz.erik.opi.i18n.UiLang
import xyz.erik.opi.settings.OPI_VERSION_URL
import xyz.erik.opi.settings.httpGet
import xyz.erik.opi.settings.parseComponentJson
import xyz.erik.opi.settings.parseVersionJson
import java.io.File
import java.util.Locale

/**
 * 语音引擎原生库：三档都不随 APK 提供（2027-01-01 起完整包也按需下载），
 * 在「设置 → 语音」下载。库来自本站稳定组件目录，逐个文件大小 + SHA-256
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

    /** 引擎目录格式版本：3 = v3 独立目录 + 解压后实际 dlopen 验证通过才写标记。 */
    const val ENGINE_FORMAT = 3
    private const val FORMAT_FILE = ".format"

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
        spec()?.let { File(AsrModels.root(context), "engine/v$ENGINE_FORMAT/${it.abi}") }

    /** 四个 .so 均已落地非空（不含格式/加载校验；仅供下载器验证阶段使用）。 */
    fun libsReady(context: Context): Boolean {
        val dir = root(context) ?: return false
        return LIBS.all { File(dir, it).length() > 0L }
    }

    fun ready(context: Context): Boolean {
        val dir = root(context) ?: return false
        val format = runCatching { File(dir, FORMAT_FILE).readText().trim().toInt() }.getOrDefault(0)
        if (format != ENGINE_FORMAT) return false
        return LIBS.all { File(dir, it).length() > 0L }
    }

    /** 解压并**实际加载成功**后写入格式标记；旧目录（含曾误标为 2 的坏引擎）一律失效。 */
    fun writeFormat(dir: File) {
        File(dir, FORMAT_FILE).writeText(ENGINE_FORMAT.toString())
    }

    /** 下载成功并验证后可清掉旧布局（engine/<abi> 与 v1/v2）避免残留占用；不影响当前 v3。 */
    fun cleanupLegacy(context: Context) {
        val abi = abi() ?: return
        val base = File(AsrModels.root(context), "engine")
        File(base, abi).deleteRecursively()
        File(base, "v1").deleteRecursively()
        File(base, "v2").deleteRecursively()
    }

    /** 下载目录里的 .so 必须带执行位；旧版本下载的文件没有，加载前也要补。 */
    fun markExecutable(file: File) {
        if (!file.canExecute()) runCatching { file.setExecutable(true, false) }
        if (!file.canRead()) runCatching { file.setReadable(true, true) }
    }

    fun componentKey(): String? = spec()?.let { "asr-engine-android-${it.abi}" }

    fun mb(bytes: Long): String = "${(bytes + 1_048_575L) / 1_048_576L} MB"

    private data class SiteEngine(val version: String?, val remote: RemoteEngine)

    private fun siteSpec(): SiteEngine? = runCatching {
        val key = componentKey() ?: return@runCatching null
        val text = httpGet(OPI_VERSION_URL, 8_000)
        val pkg = parseComponentJson(text, key) ?: return@runCatching null
        val sha = pkg.sha256 ?: return@runCatching null
        val size = pkg.size ?: return@runCatching null
        val name = spec()?.zipName ?: return@runCatching null
        val fallback = "https://github.com/erikwang2013/opi/releases/download/" +
            "v${BuildConfig.VERSION_NAME}/$name"
        SiteEngine(parseVersionJson(text), RemoteEngine(pkg.url, fallback, size, sha))
    }.getOrNull()

    /**
     * 从官网清单取组件地址/大小/SHA-256；官网清单版本必须与本应用一致，且
     * 有 GitHub Release 同版本资产时大小/摘要也要一致，否则改用 Release 资产。
     * 清单不可用/版本滞后时**不猜**地址 —— 没有可信校验值的下载宁可不让下。
     */
    fun remoteSpec(): Result<RemoteEngine> = runCatching {
        val site = siteSpec()
        // 官网清单已是当前版本就直接用，避免每次下载都卡 GitHub API 超时；
        // 只有清单缺失/版本滞后时才查 Release 并比对摘要。
        val siteMatches = site != null && sameVersion(site.version, BuildConfig.VERSION_NAME)
        val release = if (siteMatches) null else releaseSpec()
        chooseEngineRemote(site?.remote, site?.version, BuildConfig.VERSION_NAME, release)
            ?: error(
                UiLang.t("Speech engine manifest does not match this app version") +
                    " (${site?.version ?: "?"} ≠ ${BuildConfig.VERSION_NAME})",
            )
    }

    /**
     * 官网清单缺失/版本滞后/摘要不一致时的校验与兜底：GitHub release 同名资产的
     * size/digest 是权威的。官网清单已是当前版本时 `remoteSpec` 不会调用本函数，
     * 避免每次下载都卡 GitHub API 超时。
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

/**
 * 选择语音引擎下载源：官网清单只有「版本号等于当前应用 + （Release 可得时）大小/摘要
 * 一致」才采用；否则用当前版本 GitHub Release 资产。防止官网清单滞后时把旧引擎
 * （如缺 SONAME 的 v1.31.23 引擎）当成合格包下载并写标记。
 */
internal fun sameVersion(a: String?, b: String?): Boolean =
    a != null && b != null &&
        a.trim().removePrefix("v") == b.trim().removePrefix("v")

internal fun chooseEngineRemote(
    site: RemoteEngine?,
    siteVersion: String?,
    appVersion: String,
    release: RemoteEngine?,
): RemoteEngine? {
    val siteMatches = site != null && sameVersion(siteVersion, appVersion)
    val agrees = release == null || (site != null &&
        site.size == release.size && site.sha256.equals(release.sha256, ignoreCase = true))
    if (siteMatches && agrees) return site
    return release ?: if (siteMatches) site else null
}
