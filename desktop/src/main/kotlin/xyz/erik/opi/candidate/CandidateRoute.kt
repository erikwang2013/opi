// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 候选管道的**版本隔离 + 消息取舍**（2026-10-25 从 PipeServer.kt 拆出：那边
//! 加双管道后正好 500 行，门禁无余量）。纯常量/纯函数，Linux 可单测；管道读写
//! 仍在 PipeServer.kt。

package xyz.erik.opi.candidate

/**
 * 新版 TSF 客户端用的认证管道（与 Rust 侧 candidate_io.rs 的 PIPE_NAME 一致）。
 * 仅此管道要求握手认证，避免 v2 回退给未认证对端。
 */
internal const val PRIMARY_PIPE_NAME = "\\\\.\\pipe\\opi-v3"

/**
 * v1.31.23 及更早 DLL 使用的 v2 兼容管道（无认证，过渡期保留；升级重启后消失）。
 * 旧 DLL 只认这个名字，新版候选窗继续为它们提供候选。
 */
internal const val V2_COMPAT_PIPE_NAME = "\\\\.\\pipe\\opi-v2"

/** 2026-10-25 之前的旧管道名（已下线服务端；仅保留常量作历史兼容判断）。 */
internal const val LEGACY_PIPE_NAME = "\\\\.\\pipe\\opi"

/** show 消息来自哪条管道；同一时刻只有一条能驱动候选窗内容。 */
internal enum class CandidateSource { NONE, PRIMARY, LEGACY }

/**
 * 该不该接受这条 `show`：PRIMARY 永远优先；LEGACY 只在 PRIMARY 没在显示时接受。
 * 纯函数，Linux 可单测（见 CandidatePipeRoutingTest）。
 */
internal fun acceptsShow(current: CandidateSource, from: CandidateSource): Boolean =
    from == CandidateSource.PRIMARY || current != CandidateSource.PRIMARY

/**
 * 管道断开时该不该清掉候选窗：
 * · PRIMARY 断开：只在当前显示的不是 LEGACY 时清（PRIMARY 接管过才清）；
 *   新应用只是激活、没打过字时，不能把旧应用正显示的候选一起藏掉。
 * · LEGACY 断开：只在当前显示的就是它时清。
 */
internal fun hidesModel(current: CandidateSource, from: CandidateSource): Boolean = when (from) {
    CandidateSource.PRIMARY -> current != CandidateSource.LEGACY
    CandidateSource.LEGACY -> current == CandidateSource.LEGACY
    CandidateSource.NONE -> false
}
