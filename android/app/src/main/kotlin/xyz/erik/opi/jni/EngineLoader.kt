// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.jni

import android.content.Context
import android.util.Log
import java.io.File
import java.io.IOException
import java.util.concurrent.Executor
import java.util.concurrent.Executors

import xyz.erik.opi.engine.InputScheme
import xyz.erik.opi.settings.ImePreferences

/**
 * luna.opid 资产加载编排（对齐 flutter engine_controller.dart _loadLuna）：
 * - 资产解压到 filesDir；不存在或 size 不一致即重拷（app 升级后 asset 更新而旧文件残留）
 * - OpiEngine.load(path) 失败 → load(null) 回退内置 35 词词库（Rust install 语义）
 *
 * 纯 JVM 可测：needsCopy/loadAsset 不依赖 android.*，注入 FileOps/LoadApi 即可
 * （JVM 单测中 android.util.Log 为 stub，会抛 "not mocked"——日志只留在生产入口）。
 */
object EngineLoader {

    const val ASSET_NAME = "luna.opid"
    const val FILE_NAME = "luna.opid"
    const val ASSET_NAME_TRAD = "trad.opid"
    const val FILE_NAME_TRAD = "trad.opid"
    /** 笔画词典（2026-10-09，笔画键盘 / 生僻字键盘）。5.4MB —— 同样走 size 校验重拷。 */
    const val ASSET_NAME_STROKE = "stroke.opid"

    /** 五笔码表两张（2026-10-14，M4）：按用户选的方案装**一张**（见 `load` 的尾段）。 */
    const val ASSET_NAME_WUBI86 = "wubi86.opid"
    const val ASSET_NAME_WUBI98 = "wubi98.opid"
    const val FILE_NAME_STROKE = "stroke.opid"
    /** 五笔码表的落地名（两张，按方案二选一；见 [ASSET_NAME_WUBI86] 段）。 */
    const val FILE_NAME_WUBI86 = "wubi86.opid"
    const val FILE_NAME_WUBI98 = "wubi98.opid"
    private const val TAG = "EngineLoader"

    /**
     * 词库装载的后台线程（2026-10-28）：首次 36MB 拷贝/校验 + Rust install（百毫秒级）
     * 此前同步占着 IME 主线程。单线程足够 —— 两个调用方（IME 启动、设置页）本来就串行在
     * [load] 的锁上。
     */
    internal val io: Executor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "opi-engine-loader").apply { isDaemon = true }
    }

    /** 文件操作抽象（JVM 测试注入假实现）。 */
    interface FileOps {
        /**
         * 资产大小（字节）；无法获取（如资产在 APK 中为 gzip 压缩、openFd 不可用）
         * 返回 null → 视为需要重拷，走 readAsset 完整读取。缺失/损坏不在此抛错。
         */
        fun assetLength(): Long?

        /** 读资产字节。资产缺失/损坏抛 IOException。 */
        @Throws(IOException::class)
        fun readAsset(): ByteArray

        /** 目标文件当前大小；不存在返回 null。 */
        fun existingSize(): Long?

        /** 覆盖写目标文件。 */
        fun write(bytes: ByteArray)

        /** 流式拷贝资产到目标（生产覆写；测试默认仍走可观测的 readAsset+write）。 */
        @Suppress("UNUSED_PARAMETER")
        fun copyAssetTo(target: File) {
            write(readAsset())
        }
    }

    /** 引擎加载抽象（JVM 测试注入假实现；生产为 OpiEngine）。 */
    fun interface LoadApi {
        /** 加载 path；null/空串 → 内置回退词库；坏路径 → false。 */
        fun load(path: String?): Boolean
    }

    /** 繁体词典加载抽象（trad 是可选增强：失败不回退内置，不触碰已装的 luna）。 */
    fun interface LoadTradApi {
        fun loadTrad(path: String): Boolean
    }

    /** 笔画词典加载抽象（同上，可选增强：失败 = 笔画方案回退普通路径）。 */
    /** 五笔装载口（`OpiEngine.loadWubi`）—— 与 LoadStrokeApi 同一条形状（可注入假实现）。 */
    fun interface LoadWubiApi {
        fun loadWubi(path: String): Boolean
    }

    fun interface LoadStrokeApi {
        fun loadStroke(path: String): Boolean
    }

    /** size 校验重拷规则（对齐 flutter：不存在或 size 不一致即重拷）。 */
    fun needsCopy(assetSize: Long, existingSize: Long?): Boolean =
        existingSize == null || existingSize != assetSize

    /**
     * 编排（纯 JVM，无 android.*）：先查资产 size（命中已缓存副本则跳过 1.7MB 字节读取）→
     * 需重拷时 readAsset+write → load(path)。
     * 任一步 I/O 失败（资产缺失/损坏/写盘失败）→ load(null) 回退内置 35 词词库，返回 false
     * （不抛异常，避免 IME 进程在 onCreateInputView 崩溃）；load 失败同样回退。
     *
     * **边界（别把这里当作「so 坏了也不崩」的保证）**：本函数只覆盖**词库**层面的失败。
     * so 缺失/ABI 不匹配是另一个失败域，且发生得更早 —— `OpiEngine` 是 object，
     * `OpiImeService.kt:28` 的 `EngineController()` 默认参数在 Service 构造时就触碰它
     * （`System.loadLibrary` 在类初始化里），`SettingsScreen` 首次组合也读 `OpiEngine`，
     * 两者都在 EngineLoader 之前。要让那种情形也降级，得在 `OpiEngine` 的类初始化处加守卫。
     */
    fun loadAsset(fileOps: FileOps, api: LoadApi, targetPath: String): Boolean {
        try {
            val assetSize = fileOps.assetLength()
            if (assetSize == null) {
                // 基础包不随包任何词库：设置页下载到 filesDir 后直接装这份。
                val existing = fileOps.existingSize()
                if (existing == null || existing <= 0L) {
                    fallback(api)
                    return false
                }
            } else if (needsCopy(assetSize, fileOps.existingSize())) {
                fileOps.copyAssetTo(File(targetPath))
            }
        } catch (e: IOException) {
            fallback(api) // I/O 失败 → 回退内置词库（与 flutter catch → loadFallback 一致）
            return false
        } catch (e: Exception) {
            fallback(api) // 兜底：任何异常都不得让 IME 崩溃
            return false
        }
        // 捕 Throwable 是有意的：OpiEngine 是 object，init 里 System.loadLibrary("opi_ffi")
        // 失败抛的是 UnsatisfiedLinkError（Error 而非 Exception）——so 缺失/ABI 不匹配时
        // catch(Exception) 拦不住，设置页会在启动时直接崩。
        val ok = try {
            api.load(targetPath)
        } catch (e: Throwable) {
            false
        }
        if (!ok) fallback(api)
        return ok
    }

    /**
     * 回退装载内置 35 词词库。**必须自己护 throwable**：死 .so 时 `OpiEngine` 的类初始化
     * 已失败，每次访问都抛 `NoClassDefFoundError`/`UnsatisfiedLinkError`（都是 `Error`），
     * 在调用点外面套 `catch (Exception)` 拦不住 —— 崩溃只会从「装载失败」推后到「回退失败」。
     * 集中在这一处，三个调用点（两个 I/O catch + load 失败）都不会漏。
     */
    private fun fallback(api: LoadApi) {
        try {
            api.load(null)
        } catch (e: Throwable) {
            // so 自身不可用：无路可退，交由调用方按 result=false 处理
        }
    }

    /**
     * 繁体资产编排：与 loadAsset 相同的 size 校验重拷；失败只返回 false 并保留主词典
     * （spec 2026-08-15 错误处理：trad.opid 加载失败 → 繁体模式回退查简体库，logcat 告警）。
     */
    fun loadTradAsset(fileOps: FileOps, api: LoadTradApi, targetPath: String): Boolean {
        try {
            val assetSize = fileOps.assetLength()
            val existing = fileOps.existingSize()
            if (assetSize == null) {
                // 基础包没有随包资产：设置页下载到 filesDir 后直接装这份。
                if (existing == null || existing <= 0L) return false
            } else if (needsCopy(assetSize, existing)) {
                fileOps.copyAssetTo(File(targetPath))
            }
        } catch (e: Exception) {
            return false
        }
        // 同 loadAsset 的 Throwable 理由：生产入口 load(context) 紧接 luna 之后调本函数，
        // 这里漏掉 Error 会在同一进程里照样崩（trad 是可选增强，失败只降级不崩）。
        return try {
            api.loadTrad(targetPath)
        } catch (e: Throwable) {
            false
        }
    }

    /**
     * 笔画资产编排：与 loadTradAsset 逐行同构（size 校验重拷 + 失败只降级）——
     * stroke.opid 是留给「笔画键盘 / 生僻字键盘」的可选增强，加载失败只让那两个方案
     * 回退普通路径（logcat 告警），不碰 luna/trad。
     */
    fun loadStrokeAsset(fileOps: FileOps, api: LoadStrokeApi, targetPath: String): Boolean {
        try {
            val assetSize = fileOps.assetLength()
            val existing = fileOps.existingSize()
            if (assetSize == null) {
                if (existing == null || existing <= 0L) return false
            } else if (needsCopy(assetSize, existing)) {
                fileOps.copyAssetTo(File(targetPath))
            }
        } catch (e: Exception) {
            return false
        }
        return try {
            api.loadStroke(targetPath)
        } catch (e: Throwable) {
            false
        }
    }

    /**
     * 五笔码表资产编排：与 loadStrokeAsset 逐行同构（size 校验重拷 + 失败只降级）——
     * 码表是留给「五笔」方案的可选增强，装载失败只让那个方案回退普通路径（logcat 告警），
     * 不碰 luna/trad/stroke。
     */
    fun loadWubiAsset(fileOps: FileOps, api: LoadWubiApi, targetPath: String): Boolean {
        try {
            val assetSize = fileOps.assetLength()
            val existing = fileOps.existingSize()
            if (assetSize == null) {
                if (existing == null || existing <= 0L) return false
            } else if (needsCopy(assetSize, existing)) {
                fileOps.copyAssetTo(File(targetPath))
            }
        } catch (e: Exception) {
            return false
        }
        return try {
            api.loadWubi(targetPath)
        } catch (e: Throwable) {
            false
        }
    }

    /**
     * luna 是否已在本进程装好（以及当时的结果）。
     *
     * **不能重复 `OpiEngine.load`**：设置页与 IME 服务同进程、共用 Rust 单例，
     * `install` 会连**输入方案 / 模式 / 开关 / trad/stroke/wubi 挂载**一起重置。
     * 用户报障「打开输入法 app，再到其他 app 输入无反应」＝设置页（launcher）
     * 把 IME 正在用的 9 键/14 键方案重置成默认全键盘，返回后按键不出候选。
     * 因此 luna 只装一次；trad/stroke/wubi 仍每次重挂（它们不重置主引擎）。
     */
    internal class LunaLoadGate {
        private var done = false
        private var result = false

        /** 成功一次后固定返回 true 且不再调用 [block]；失败不置位，下次重试。 */
        @Synchronized
        fun run(block: () -> Boolean): Boolean {
            if (done) return result
            val r = block()
            if (r) {
                done = true
                result = true
            }
            return r
        }
    }

    private val lunaGate = LunaLoadGate()
    /** 可选词典（trad/stroke/wubi）每进程只挂一次（2026-10-26）；方案变了再重挂。 */
    private var optionalLoaded = false
    private var optionalPlan = ""
    /** 各表各自只成功装一次；首帧跳过的表由 [preloadOptional] 补。 */
    private var tradLoaded = false
    private var strokeLoaded = false
    private var wubiLoaded = false

    /** 生产入口：assets/luna.opid → filesDir/luna.opid → OpiEngine。 */
    @Synchronized
    fun load(context: Context): Boolean = load(context, deferUnusedOptional = false)

    /**
     * 首帧装载：只装 luna/trad 与**当前持久化方案**需要的笔画/五笔表。首帧省下
     * 无关码表的 8MB 校验/解析；其余由 [preloadOptional] 在键盘就绪后补。
     */
    @Synchronized
    fun loadFast(context: Context): Boolean = load(context, deferUnusedOptional = true)

    /** 键盘就绪后的后台补齐（[io] 单线程，排在 bootEngine 之后）。 */
    @Synchronized
    fun preloadOptional(context: Context) {
        load(context, deferUnusedOptional = false)
    }

    @Synchronized
    private fun load(context: Context, deferUnusedOptional: Boolean): Boolean {
        val target = File(context.filesDir, FILE_NAME)
        // 已装好 ⇒ 跳过 install（保留方案/模式/开关）；失败（回退内置）不置位，
        // 下次调用继续尝试，与旧的「每次视图创建都重试」语义一致。
        val result = lunaGate.run {
            loadAsset(
                fileOps = object : FileOps {
                    override fun assetLength(): Long? = try {
                        context.assets.openFd(ASSET_NAME).use { it.length }
                    } catch (e: IOException) {
                        null // gzip 压缩资产 openFd 不可用 → 视为需要重拷，走完整读取
                    }

                    override fun readAsset(): ByteArray =
                        context.assets.open(ASSET_NAME).use { it.readBytes() }

                    override fun existingSize(): Long? =
                        if (target.exists()) target.length() else null

                    override fun write(bytes: ByteArray) {
                        target.writeBytes(bytes)
                    }

                    override fun copyAssetTo(dest: File) {
                        context.assets.open(ASSET_NAME).use { input ->
                            dest.outputStream().use { output -> input.copyTo(output) }
                        }
                    }
                },
                api = LoadApi { OpiEngine.load(it) },
                targetPath = target.absolutePath,
            )
        }
        if (result) Log.i(TAG, "luna loaded (${target.length()} bytes)")
        else Log.w(TAG, "luna load failed, engine on builtin fallback dict")

        // 2026-10-26：每次建输入视图都重装 trad/stroke/wubi 会重复哈希 12.4MB + 89 万
        // 条目访问（手机冷启动 100ms+）。成功后按进程缓存；切换五笔方案才重挂。
        val prefs = ImePreferences.from(context)
        val plan = prefs.wubiPlan
        if (optionalLoaded && optionalPlan == plan) {
            prefs.applyWubiSettings()
            return result
        }
        if (optionalPlan != plan) {
            // 五笔方案换表（86↔98）：旧表不能算数。
            optionalPlan = plan
            wubiLoaded = false
        }
        // 首帧只装当前方案要用的表；别把「跳过」当成「装载失败」。
        val scheme = prefs.inputMode.scheme
        val wantStroke = !deferUnusedOptional || scheme == InputScheme.STROKE
        val wantWubi = !deferUnusedOptional || scheme == InputScheme.WUBI

        // trad 可选增强：失败仅告警，不影响 luna 主词典（OpiEngine.loadTrad 严格加载）
        val tradTarget = File(context.filesDir, FILE_NAME_TRAD)
        val tradOk = tradLoaded || loadTradAsset(
            fileOps = object : FileOps {
                override fun assetLength(): Long? = try {
                    context.assets.openFd(ASSET_NAME_TRAD).use { it.length }
                } catch (e: IOException) {
                    null
                }

                override fun readAsset(): ByteArray =
                    context.assets.open(ASSET_NAME_TRAD).use { it.readBytes() }

                override fun existingSize(): Long? =
                    if (tradTarget.exists()) tradTarget.length() else null

                override fun write(bytes: ByteArray) {
                    tradTarget.writeBytes(bytes)
                }
            },
            api = LoadTradApi { OpiEngine.loadTrad(it) },
            targetPath = tradTarget.absolutePath,
        )
        if (tradOk) {
            tradLoaded = true
            Log.i(TAG, "trad loaded (${tradTarget.length()} bytes)")
        } else {
            Log.w(TAG, "trad load failed, Traditional mode falls back to simplified dict")
        }

        // stroke 可选增强（2026-10-09）：失败仅告警，笔画方案回退普通路径
        val strokeTarget = File(context.filesDir, FILE_NAME_STROKE)
        val strokeOk = strokeLoaded || if (!wantStroke) false else loadStrokeAsset(
            fileOps = object : FileOps {
                override fun assetLength(): Long? = try {
                    context.assets.openFd(ASSET_NAME_STROKE).use { it.length }
                } catch (e: IOException) {
                    null
                }

                override fun readAsset(): ByteArray =
                    context.assets.open(ASSET_NAME_STROKE).use { it.readBytes() }

                override fun existingSize(): Long? =
                    if (strokeTarget.exists()) strokeTarget.length() else null

                override fun write(bytes: ByteArray) {
                    strokeTarget.writeBytes(bytes)
                }
            },
            api = LoadStrokeApi { OpiEngine.loadStroke(it) },
            targetPath = strokeTarget.absolutePath,
        )
        if (strokeOk) {
            strokeLoaded = true
            Log.i(TAG, "stroke loaded (${strokeTarget.length()} bytes)")
        } else if (wantStroke) {
            Log.w(TAG, "stroke load failed, Stroke scheme falls back to the plain path")
        }

        // 五笔码表（2026-10-14，M4 第二波）：**按方案装一张**（86/98 二选一 —— 两表码
        // 空间重叠、权重不可比，同时进引擎就是两套体系打架，见 desktop 的 Wubi.kt 与
        // fcitx5 的 opi_wubi.h 同一条裁决）。方案读自偏好（缺省 86）。失败仅告警。
        val wubiAsset = if (plan == "98") ASSET_NAME_WUBI98 else ASSET_NAME_WUBI86
        val wubiFile = if (plan == "98") FILE_NAME_WUBI98 else FILE_NAME_WUBI86
        val wubiTarget = File(context.filesDir, wubiFile)
        val wubiOk = wubiLoaded || if (!wantWubi) false else loadWubiAsset(
            fileOps = object : FileOps {
                override fun assetLength(): Long? = try {
                    context.assets.openFd(wubiAsset).use { it.length }
                } catch (e: IOException) {
                    null
                }

                override fun readAsset(): ByteArray =
                    context.assets.open(wubiAsset).use { it.readBytes() }

                override fun existingSize(): Long? =
                    if (wubiTarget.exists()) wubiTarget.length() else null

                override fun write(bytes: ByteArray) {
                    wubiTarget.writeBytes(bytes)
                }
            },
            api = LoadWubiApi { OpiEngine.loadWubi(it) },
            targetPath = wubiTarget.absolutePath,
        )
        if (wubiOk) {
            wubiLoaded = true
            Log.i(TAG, "wubi($plan) loaded (${wubiTarget.length()} bytes)")
        } else if (wantWubi) {
            Log.w(TAG, "wubi($plan) load failed, Wubi scheme falls back to the plain path")
        }

        // 五键（风格/混输进入方式/个数/回车/自动上屏）也在这一刻推给引擎 —— 引擎刚建好，
        // 正是「配置 → 引擎」的落点（与 fcitx5 的 applyOpiSettings、TSF 的 apply_settings
        // 同一条）。方案不在这里（它已经在上面决定了装哪张表）。
        // 值域/名字 → 整数码的换算在 WubiNames.kt（锁步门禁比对 engine_wubi.rs）。
        // 只有整套可选表都挂上才置位；任一失败保留重试（下次视图创建再装）。
        optionalLoaded = tradLoaded && strokeLoaded && wubiLoaded
        prefs.applyWubiSettings()
        return result
    }
}
