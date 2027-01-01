// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.engine

import xyz.erik.opi.jni.OpiEngine
import java.lang.reflect.Proxy

/**
 * 生产引擎入口：libopi_ffi 加载失败时返回一个「安全空实现」代理，
 * 让 Service/设置页/候选状态机按无候选、空缓冲降级而不是在构造期崩循环。
 * JVM 测试传入假实现，不经过这里。
 */
internal fun defaultEngineApi(): OpiEngineApi {
    if (OpiEngine.nativeAvailable) return OpiEngine
    return Proxy.newProxyInstance(
        OpiEngineApi::class.java.classLoader,
        arrayOf(OpiEngineApi::class.java),
    ) { _, method, _ ->
        when (method.name) {
            "pageSize" -> 8
            "toString" -> "UnavailableEngineApi"
            else -> when (method.returnType) {
                Int::class.javaPrimitiveType -> 0
                Boolean::class.javaPrimitiveType -> false
                String::class.java -> ""
                else -> null
            }
        }
    } as OpiEngineApi
}
