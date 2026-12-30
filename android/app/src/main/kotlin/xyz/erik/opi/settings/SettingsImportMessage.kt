// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.engine.UserWordStore

/** 用户词导入结果 → 给用户看的一句话（设置页与应用内导入共用）。 */
internal fun importResultMessage(result: UserWordStore.ImportResult): String = when (result) {
    is UserWordStore.ImportResult.Imported ->
        if (result.count == 0) "词表里没有词条" else "已导入 ${result.count} 条"
    is UserWordStore.ImportResult.Rejected -> "导入失败：${result.reason}"
}
