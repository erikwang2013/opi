// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.asr

import android.content.Context
import java.io.File
import java.util.Locale

/**
 * 模型目录与固定校验值。模型**不进 APK**：下载到应用私有 `filesDir/asr`，
 * 下载时逐个文件校验 SHA-256 后再写 `manifest.json`（opi-asr 的加载器按它
 * 校验路径与大小；加载前由 Rust 重算全量 SHA-256（verify_models=true），见 AsrRuntime 的
 * `verify_models=true`）。
 *
 * 文件与哈希取自 opi-asr 真机基准使用的模型（crates/opi-asr/tests/real_wav.rs 同一套）。
 */
internal data class AsrModelFile(
    val path: String,
    val url: String,
    val fallback: String? = null,
    /** 官方/本服务都不通时的最后兜底（镜像或代理）。 */
    val mirror: String? = null,
    val bytes: Long,
    val sha256: String,
    val role: String,
)

internal data class AsrModelPack(
    val id: String,
    val dir: String,
    val title: String,
    val files: List<AsrModelFile>,
) {
    val bytes: Long get() = files.sumOf { it.bytes }
    val sha256: String get() = files.first().sha256
}

internal object AsrModels {
    const val SENSE_VOICE_ID = "sensevoice"
    const val WHISPER_ID = "whisper"
    const val VAD_BYTES = 643_854L
    const val VAD_SHA256 = "9e2449e1087496d8d4caba907f23e0bd3f78d91fa552479bb9c23ac09cbb1fd6"

    // 官方源优先；官方不通再走本站组件目录；国内镜像最后兜底。
    private const val SV_BASE =
        "https://huggingface.co/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/main/"
    private const val WH_BASE =
        "https://huggingface.co/csukuangfj/sherpa-onnx-whisper-small.en/resolve/main/"
    private const val SV_MIRROR =
        "https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/main/"
    private const val WH_MIRROR =
        "https://hf-mirror.com/csukuangfj/sherpa-onnx-whisper-small.en/resolve/main/"
    private const val SITE = "https://opi.erik.xyz/download/components/asr/"
    private const val VAD_OFFICIAL =
        "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx"
    private const val VAD_SITE = SITE + "vad/silero_vad.onnx"
    private const val VAD_PROXY = "https://gh-proxy.com/" + VAD_OFFICIAL

    val senseVoice = AsrModelPack(
        id = SENSE_VOICE_ID,
        dir = "sensevoice",
        title = "SenseVoice (Chinese/English, recommended)",
        files = listOf(
            AsrModelFile(
                "model.int8.onnx",
                SV_BASE + "model.int8.onnx",
                SITE + "sensevoice/model.int8.onnx",
                SV_MIRROR + "model.int8.onnx",
                239_233_841,
                "c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51",
                "model",
            ),
            AsrModelFile(
                "tokens.txt",
                SV_BASE + "tokens.txt",
                SITE + "sensevoice/tokens.txt",
                SV_MIRROR + "tokens.txt",
                315_894,
                "f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc",
                "tokens",
            ),
        ),
    )

    val whisper = AsrModelPack(
        id = WHISPER_ID,
        dir = "whisper-small.en",
        title = "Whisper small.en (high-accuracy English)",
        files = listOf(
            AsrModelFile(
                "small.en-encoder.int8.onnx",
                WH_BASE + "small.en-encoder.int8.onnx",
                SITE + "whisper-small.en/small.en-encoder.int8.onnx",
                WH_MIRROR + "small.en-encoder.int8.onnx",
                112_442_483,
                "8bdac288f369aa94ee2194059238c465ed82ea9d47ee8fa4a8c0a891873e462f",
                "encoder",
            ),
            AsrModelFile(
                "small.en-decoder.int8.onnx",
                WH_BASE + "small.en-decoder.int8.onnx",
                SITE + "whisper-small.en/small.en-decoder.int8.onnx",
                WH_MIRROR + "small.en-decoder.int8.onnx",
                262_223_042,
                "710ccf890e10f3faa15f51ec346081a2723c9f3adb6e4da81c6573a5a6f877fb",
                "decoder",
            ),
            AsrModelFile(
                "small.en-tokens.txt",
                WH_BASE + "small.en-tokens.txt",
                SITE + "whisper-small.en/small.en-tokens.txt",
                WH_MIRROR + "small.en-tokens.txt",
                835_554,
                "306cd27f03c1a714eca7108e03d66b7dc042abe8c258b44c199a7ed9838dd930",
                "tokens",
            ),
        ),
    )

    val packs = listOf(senseVoice, whisper)

    fun pack(id: String): AsrModelPack =
        packs.firstOrNull { it.id == id } ?: error("unknown ASR model pack: $id")

    fun root(context: Context): File = File(context.filesDir, "asr")

    fun packDir(context: Context, pack: AsrModelPack): File = File(root(context), pack.dir)

    fun vadFile(context: Context): File = File(root(context), "vad/silero_vad.onnx")

    fun vadReady(context: Context): Boolean = vadFile(context).length() == VAD_BYTES

    /**
     * 需要 VAD + 清单 + 每个文件的存在与大小；加载前 Rust 仍会做完整 SHA-256
     * 校验（verify_models=true，工作线程，不卡主线程）。
     */
    fun packReady(context: Context, pack: AsrModelPack): Boolean {
        if (!vadReady(context)) return false
        val dir = packDir(context, pack)
        if (!File(dir, "manifest.json").isFile) return false
        return pack.files.all { File(dir, it.path).length() == it.bytes }
    }

    fun modelReady(context: Context, whisper: Boolean): Boolean =
        packReady(context, if (whisper) this.whisper else senseVoice)

    fun selected(context: Context, whisper: Boolean): AsrModelPack =
        if (whisper) this.whisper else senseVoice

    /** 下载器与内置模型解压共用：manifest.json 必须与 Rust 加载器逐字段一致。 */
    fun writeManifest(dir: File, pack: AsrModelPack) {
        val files = org.json.JSONArray()
        for (f in pack.files) {
            files.put(
                org.json.JSONObject()
                    .put("path", f.path)
                    .put("size", f.bytes)
                    .put("sha256", f.sha256)
                    .put("role", f.role),
            )
        }
        val json = org.json.JSONObject().put("version", 1).put("files", files).toString()
        val tmp = File(dir, "manifest.json.part")
        tmp.writeText(json)
        val manifest = File(dir, "manifest.json")
        if (!tmp.renameTo(manifest)) {
            manifest.delete()
            if (!tmp.renameTo(manifest)) {
                tmp.copyTo(manifest, overwrite = true)
                tmp.delete()
            }
        }
    }

    fun vadUrls(): List<String> = listOf(VAD_OFFICIAL, VAD_SITE, VAD_PROXY)

    /** 原生库只打包 64 位（armeabi-v7a 内存风险）：设置页据此隐藏无意义的下载入口。 */
    fun abiSupported(): Boolean = AsrEngine.abi() != null

    /** 向上取整 MiB，含 VAD 时 SenseVoice≈230、Whisper≈359，与桌面/站点口径一致。 */
    fun mb(bytes: Long): String = "${(bytes + 1_048_575L) / 1_048_576L} MB"
}
