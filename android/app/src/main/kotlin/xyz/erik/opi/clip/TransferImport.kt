// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File

/**
 * 入站传输的落点导入（2026-11-04 用户裁决「所有端保存到 Download/opi」）。
 *
 * 传输内核只会写普通文件路径，不能写 `content://`；Android 10+ 又不允许应用直接
 * 往公共 Download 写普通路径。所以内核先写 `ClipRuntime.incomingSaveDir` 给出的
 * 应用专属暂存目录，完成后由本文件导入公共 Download/opi：
 * · Android 10+：MediaStore.Downloads（RELATIVE_PATH="Download/opi"，子目录保留在 opi 下）；
 * · Android 9 及以下：直接写公共目录（需要存储权限，未授权则保留暂存目录）。
 *
 * 返回给 UI 的落点：全部成功 = 公共 Download/opi 绝对路径；部分失败/无权限 = 暂存路径，
 * 文件不丢。调用方必须在后台线程运行（大文件复制耗时）。
 */
internal fun importIncomingToPublicDownloads(
    context: Context,
    source: File,
    subdir: String = "",
): String? {
    if (!source.isDirectory) return null
    val sub = safeTransferSubdir(subdir)
    val files = source.walkTopDown().filter { it.isFile }.toList()
    if (files.isEmpty()) {
        source.deleteRecursively()
        return publicTransferPath(sub)
    }
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        importViaMediaStore(context, source, files, sub)
    } else {
        importViaLegacyStorage(context, source, files, sub)
    }
}

/** 只允许在公共 Download/opi 下再套一层（可多级）自定义子目录。 */
internal fun normalizeTransferSubdir(raw: String): String =
    raw.trim().replace('\\', '/').trim('/')

/** 读取边界用：非法子目录（含 . / .. 等）回退默认目录，不拼进任何路径。 */
internal fun safeTransferSubdir(raw: String): String =
    if (transferSaveSubdirError(raw) == null) normalizeTransferSubdir(raw) else ""

/** 空串 = 合法（默认目录）；非空 = 给用户看的原因。 */
internal fun transferSaveSubdirError(raw: String): String? {
    val t = raw.trim()
    if (t.isEmpty()) return null
    if (t.length > 80) return "Subfolder must be at most 80 characters"
    val norm = normalizeTransferSubdir(t)
    if (norm.isEmpty()) return null
    if (norm.split('/').any { it.isEmpty() || it == "." || it == ".." }) {
        return "Subfolder cannot contain . or .."
    }
    return null
}

private fun publicTransferPath(subdir: String = ""): String {
    val base = File(
        Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
        "opi",
    )
    return (if (subdir.isEmpty()) base else File(base, subdir)).absolutePath
}

private fun transferRelativePath(subdir: String, parent: String): String {
    val prefix = if (subdir.isEmpty()) "Download/opi" else "Download/opi/$subdir"
    return if (parent.isEmpty() || parent == ".") prefix else "$prefix/$parent"
}

/** Android 10+：MediaStore.Downloads，RELATIVE_PATH 取 "Download/opi/<子目录>"。 */
private fun importViaMediaStore(
    context: Context,
    source: File,
    files: List<File>,
    subdir: String,
): String {
    val resolver = context.contentResolver
    var failed = 0
    val created = mutableListOf<android.net.Uri>()
    for (file in files) {
        val parent = file.parentFile?.let { it.relativeTo(source).path }?.replace('\\', '/') ?: ""
        val relative = transferRelativePath(subdir, parent)
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, file.name)
            put(MediaStore.Downloads.MIME_TYPE, mimeForName(file.name))
            put(MediaStore.Downloads.RELATIVE_PATH, relative)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = runCatching {
            resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
        }.getOrNull()
        if (uri == null) {
            failed++
            continue
        }
        val copied = runCatching {
            resolver.openOutputStream(uri)?.use { out ->
                file.inputStream().use { input -> input.copyTo(out) }
            } ?: error("no output stream")
        }.isSuccess
        if (copied) {
            val done = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
            runCatching { resolver.update(uri, done, null, null) }
            created += uri
        } else {
            runCatching { resolver.delete(uri, null, null) }
            failed++
        }
    }
    return if (failed == 0) {
        source.deleteRecursively()
        publicTransferPath(subdir)
    } else {
        // 部分失败：回滚本次已写出的条目，避免用户重试时在公共目录出现重复文件。
        created.forEach { uri -> runCatching { resolver.delete(uri, null, null) } }
        source.absolutePath
    }
}

/** Android 9 及以下：直接写公共 Download/opi（需要存储权限；没授权就保留暂存目录）。 */
private fun importViaLegacyStorage(
    context: Context,
    source: File,
    files: List<File>,
    subdir: String,
): String {
    val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
        context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
        PackageManager.PERMISSION_GRANTED
    if (!granted) return source.absolutePath
    val public = File(publicTransferPath(subdir))
    var failed = 0
    val created = mutableListOf<File>()
    for (file in files) {
        var dst = File(public, file.relativeTo(source).path)
        dst = uniqueDestination(dst)
        val ok = runCatching {
            dst.parentFile?.mkdirs()
            file.copyTo(dst, overwrite = false)
        }.isSuccess
        if (ok) created += dst else failed++
    }
    return if (failed == 0) {
        source.deleteRecursively()
        public.absolutePath
    } else {
        // 回滚本次新增的文件（不覆盖已有文件）。
        created.forEach { runCatching { it.delete() } }
        source.absolutePath
    }
}

/** 目标已存在时追加 (1)/(2)…，避免覆盖公共目录里的同名用户文件。 */
private fun uniqueDestination(dst: File): File {
    if (!dst.exists()) return dst
    val parent = dst.parentFile ?: return dst
    val name = dst.name
    val dot = name.lastIndexOf('.')
    val stem = if (dot > 0) name.substring(0, dot) else name
    val ext = if (dot > 0) name.substring(dot) else ""
    for (i in 1..999) {
        val candidate = File(parent, "$stem ($i)$ext")
        if (!candidate.exists()) return candidate
    }
    return dst
}
