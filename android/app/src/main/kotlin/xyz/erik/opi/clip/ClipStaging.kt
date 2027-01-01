// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

import android.content.Context
import android.os.Environment
import java.io.File

/**
 * 2026-11-04：旧版把手收文件放在应用专属 `Download/opi`。升级后一次性搬到公共
 * Download/opi 并删掉旧目录；部分失败时保留旧目录（文件不丢）。
 */
internal fun migrateLegacyClipDownloads(context: Context) {
    val legacy = context.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
        ?.resolve("opi") ?: return
    if (!legacy.isDirectory) return
    Thread({
        android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND)
        runCatching { importIncomingToPublicDownloads(context, legacy) }
    }, "opi-transfer-migrate").start()
}

internal fun pruneStaleClipStaging(root: File) {
    val cutoff = System.currentTimeMillis() - 24L * 60 * 60 * 1000
    root.listFiles()?.forEach { dir ->
        if (dir.lastModified() < cutoff) runCatching { dir.deleteRecursively() }
    }
}
