// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.candidate

import org.junit.Assert.assertEquals
import org.junit.Test

class UiTextTest {
    @Test
    fun `english mode keeps English keys and translates legacy Chinese`() {
        UiLang.init("en")
        assertEquals("Settings", UiLang.t("Settings"))
        assertEquals("Settings", UiLang.t("设置"))
        assertEquals("Chinese", UiLang.t("中文"))
    }

    @Test
    fun `chinese mode translates English keys and leaves Chinese untouched`() {
        UiLang.init("zh")
        assertEquals("设置", UiLang.t("Settings"))
        assertEquals("设置", UiLang.t("设置"))
        assertEquals("中文", UiLang.t("Chinese"))
    }
}
