// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! ClipService 的轮询常量与随机令牌（从 ClipService.kt 拆出守 500 行门禁）。

package xyz.erik.opi.candidate

import java.security.SecureRandom

internal const val PEER_REFRESH_MS = 1000L
internal const val EVENT_POLL_MS = 100
internal const val IDLE_POLL_MS = 200L
internal const val LOCAL_POLL_MS = 300L
internal const val CORE_RETRY_NS = 2_000_000_000L

internal fun randomToken(): String {
    val bytes = ByteArray(16)
    SecureRandom().nextBytes(bytes)
    return buildString(32) {
        for (b in bytes) append((b.toInt() and 0xFF).toString(16).padStart(2, '0'))
    }
}
