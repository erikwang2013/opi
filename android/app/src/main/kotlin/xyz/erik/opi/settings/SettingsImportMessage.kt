// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import xyz.erik.opi.engine.UserWordStore

/** 用户词导入结果 → 给用户看的一句话（设置页与应用内导入共用）。 */
internal fun importResultMessage(result: UserWordStore.ImportResult): String = when (result) {
    is UserWordStore.ImportResult.Imported ->
        if (result.count == 0) {
            "No entries in the word list"
        } else {
            UiLang.t("Imported ") + "${result.count}" + UiLang.t(" entries")
        }
    is UserWordStore.ImportResult.Rejected ->
        UiLang.t("Import failed: ") + UiLang.t(result.reason)
}
