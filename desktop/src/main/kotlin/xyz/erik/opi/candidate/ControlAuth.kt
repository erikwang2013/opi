// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 本机控制管道的共享令牌：候选窗进程生成，状态栏/设置进程读取；防同机其他用户
//! 或其他本地进程无认证提交文本/切换输入状态。令牌文件放在用户数据目录，Unix 0600。

package xyz.erik.opi.candidate

import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.StandardCopyOption
import java.nio.file.attribute.PosixFilePermissions
import java.security.SecureRandom

internal fun controlTokenPath(): Path = dictsDir().parent.resolve("control.token")

internal fun readControlToken(path: Path = controlTokenPath()): String? =
    runCatching { Files.readString(path).trim() }.getOrNull()?.takeIf {
        it.length == 64 && it.all { c -> c in '0'..'9' || c in 'a'..'f' }
    }

internal fun ensureControlToken(path: Path = controlTokenPath()): String {
    readControlToken(path)?.let { return it }
    val bytes = ByteArray(32)
    SecureRandom().nextBytes(bytes)
    val token = bytes.joinToString("") { "%02x".format(it) }
    Files.createDirectories(path.parent)
    val tmp = Files.createTempFile(path.parent, ".control-token.", ".tmp")
    try {
        Files.writeString(tmp, token)
        runCatching { Files.setPosixFilePermissions(tmp, PosixFilePermissions.fromString("rw-------")) }
        runCatching {
            Files.move(tmp, path, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
        }.onFailure {
            Files.move(tmp, path, StandardCopyOption.REPLACE_EXISTING)
        }
    } finally {
        Files.deleteIfExists(tmp)
    }
    return token
}

internal fun withControlToken(request: String, token: String): String =
    if (request.startsWith("{")) "{\"token\":${jsonString(token)}," + request.substring(1) else request

internal fun controlTokenMatches(line: String, expected: String): Boolean {
    val given = (parseLine(line)?.get("token") as? JVal.JStr)?.v ?: return false
    if (given.length != expected.length) return false
    var diff = 0
    for (i in expected.indices) {
        diff = diff or (given[i].code xor expected[i].code)
    }
    return diff == 0
}
