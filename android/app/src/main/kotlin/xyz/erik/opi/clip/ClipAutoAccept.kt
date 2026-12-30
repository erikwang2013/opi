// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

/** 「默认接收」判据：传输开启且开关打开时，入站 offer 直接接受（出站 offer 不处理）。 */
internal fun shouldAutoAcceptTransfer(
    outgoing: Boolean,
    transferEnabled: Boolean,
    autoAccept: Boolean,
): Boolean = !outgoing && transferEnabled && autoAccept
