// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.engine

import xyz.erik.opi.pet.PetMood
import xyz.erik.opi.pet.petMood
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.After
import org.junit.Before
import org.junit.Test

class EngineControllerTest {
    private fun cands(n: Int) = Array(n) { "c$it" }

    // 假引擎允许「空缓冲 + 候选」（真引擎里这种形态只属于联想态）。本类测分页/选择/学习，
    // 开着门禁让候选原样通过；门禁关闭时要清空的行为由 EngineControllerAssociationTest 钉。
    @Before fun allowAssociation() { AssociationGate.enabled = true }
    @After fun resetGate() { AssociationGate.enabled = false }

    @Test
    fun fetchStartsAtTwoPagesAndTiledAtTwoTiledPages() {
        val fake = FakeEngine(); val ctrl = EngineController(fake)
        // 2026-11-08 裁决：首屏 2 页，之后增量翻页；平铺先备 2 个平铺页（≈4 个候选页）。
        assertEquals(2 * fake.pageSizeValue, fake.lastLimit)
        ctrl.setTiledFetch(true)
        assertEquals(4 * fake.pageSizeValue, fake.lastLimit)
        ctrl.setTiledFetch(false)
        assertEquals(2 * fake.pageSizeValue, fake.lastLimit)
    }

    @Test
    fun pageResetsOnBufferChange() {
        val fake = FakeEngine().apply { cands = cands(20) }
        val ctrl = EngineController(fake)
        ctrl.nextPage()
        ctrl.nextPage()
        assertEquals(2, ctrl.candidatePage)
        fake.buf = "ab"
        ctrl.refresh()
        assertEquals(0, ctrl.candidatePage)
    }

    @Test
    fun inputResetsPageOnBufferChange() {
        val fake = FakeEngine().apply { cands = cands(20) }
        val ctrl = EngineController(fake)
        ctrl.nextPage()
        ctrl.input("w")
        assertEquals(0, ctrl.candidatePage)
    }

    @Test
    fun inputReturnsEngineText() {
        // 引擎的返回值是标点上屏文本，此前被丢弃；调用方（KeyRouter）据此提交
        val fake = FakeEngine().apply { inputResults[","] = "，" }
        val ctrl = EngineController(fake)
        assertEquals("，", ctrl.input(","))
        // 字母键无提交文本（JUnit4 的消息参数在最前，别写成 Kotlin 版顺序）
        assertEquals("", ctrl.input("a"))
    }

    @Test
    fun pageClampsWhenCandidatesShrink() {
        val fake = FakeEngine().apply { cands = cands(20) }
        val ctrl = EngineController(fake)
        ctrl.nextPage()
        ctrl.nextPage()
        fake.cands = cands(8)
        ctrl.refresh()
        assertEquals(0, ctrl.candidatePage)
        fake.cands = null
        ctrl.refresh()
        assertEquals(0, ctrl.candidatePage)
        assertTrue(ctrl.pageCandidates.isEmpty())
    }

    @Test
    fun pageCandidatesSlicesPerPage() {
        val fake = FakeEngine().apply { cands = cands(20) }
        val ctrl = EngineController(fake)
        assertEquals(3, ctrl.candidatePageCount)
        assertEquals((0 until 8).map { "c$it" }, ctrl.pageCandidates)
        ctrl.nextPage()
        assertEquals((8 until 16).map { "c$it" }, ctrl.pageCandidates)
        ctrl.nextPage()
        assertEquals((16 until 20).map { "c$it" }, ctrl.pageCandidates)
        ctrl.nextPage() // 越界不动
        assertEquals(2, ctrl.candidatePage)
        ctrl.prevPage()
        assertEquals(1, ctrl.candidatePage)
        ctrl.prevPage()
        ctrl.prevPage()
        assertEquals(0, ctrl.candidatePage)
    }

    @Test
    fun inputRoutesToEngineAndUpdatesBuffer() {
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        ctrl.input("w")
        assertEquals(listOf("w"), fake.inputCalls)
        assertEquals("w", ctrl.buffer)
    }

    @Test
    fun shiftTapTogglesCapsLock() {
        // ⚠️ 2026-10-15 前提翻转（用户裁决「点击了就要锁定大写，再次点击取消大写」）：
        // 单击由 OFF⇄SINGLE 改为 **OFF⇄LOCK**；单次大写挪到长按（见下一条）。
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        assertEquals(ShiftState.OFF, ctrl.shiftState)
        ctrl.shiftTap()
        assertEquals(ShiftState.LOCK, ctrl.shiftState)
        assertEquals(true, fake.shiftCalls.last())
        ctrl.shiftTap()
        assertEquals(ShiftState.OFF, ctrl.shiftState)
        assertEquals(false, fake.shiftCalls.last())
    }

    @Test
    fun shiftLongPressGivesSingleWhichConsumes() {
        // 同一次改判的另一半：长按 = 单次大写（SINGLE），点一次 = 锁定又取消。
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        ctrl.shiftLongPress()
        assertEquals(ShiftState.SINGLE, ctrl.shiftState)
        assertEquals(true, fake.shiftCalls.last())
        ctrl.shiftTap() // 再点 = 锁定（不是「取消」：当前态是 SINGLE，不是 LOCK）
        assertEquals(ShiftState.LOCK, ctrl.shiftState)
        ctrl.shiftTap()
        assertEquals(ShiftState.OFF, ctrl.shiftState)
        assertEquals(false, fake.shiftCalls.last())
    }

    @Test
    fun consumeSingleShiftResetsOnlySingle() {
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        ctrl.shiftLongPress() // SINGLE（2026-10-15 起由长按给，不再是单击）
        ctrl.consumeSingleShift()
        assertEquals(ShiftState.OFF, ctrl.shiftState)
        assertEquals(false, fake.shiftCalls.last())
        // lock 不受 consume 影响
        ctrl.shiftTap()
        val n = fake.shiftCalls.size
        ctrl.consumeSingleShift()
        assertEquals(ShiftState.LOCK, ctrl.shiftState)
        assertEquals(n, fake.shiftCalls.size)
    }

    @Test
    fun switchModeClearsLockedShiftSoItCannotLeakAcrossModes() {
        // 中→繁→英 后**点** ⇧ 锁定（2026-10-15 起单击=锁定），点「中」/「繁」离开：状态
        // 必须复位，否则再切回 English 时 ⇧ 仍高亮锁定、字母全大写（shiftVisible 只是
        // 隐藏按钮，清不掉状态）。
        val fake = FakeEngine().apply { mode = EngineMode.ENGLISH.value }
        val ctrl = EngineController(fake)
        ctrl.shiftTap()
        assertEquals(ShiftState.LOCK, ctrl.shiftState)

        ctrl.switchMode(EngineMode.PINYIN)

        assertEquals(ShiftState.OFF, ctrl.shiftState)
        assertEquals(listOf(true, false), fake.shiftCalls) // 引擎侧同步关 ⇧
    }

    @Test
    fun switchModeClearsSingleShiftToo() {
        val fake = FakeEngine().apply { mode = EngineMode.ENGLISH.value }
        val ctrl = EngineController(fake)
        ctrl.shiftLongPress() // SINGLE（2026-10-15 起由长按给）
        assertEquals(ShiftState.SINGLE, ctrl.shiftState)

        ctrl.switchMode(EngineMode.TRADITIONAL)

        assertEquals(ShiftState.OFF, ctrl.shiftState)
        assertEquals(listOf(true, false), fake.shiftCalls)
    }

    @Test
    fun fromIntMapsTraditional() {
        assertEquals(EngineMode.TRADITIONAL, EngineMode.fromInt(4))
        assertEquals(EngineMode.PINYIN, EngineMode.fromInt(99))
    }

    @Test
    fun selectFromPageUsesAbsoluteIndex() {
        val fake = FakeEngine().apply {
            cands = cands(20)
            selectResults[8] = "中"
        }
        val ctrl = EngineController(fake)
        ctrl.nextPage()
        assertEquals("中", ctrl.selectFromPage(0))
        assertEquals("", ctrl.buffer) // 选中即提交，buffer 清空
    }

    @Test
    fun pageSizeComesFromEngineNotAHardcodedEight() {
        val fake = FakeEngine().apply {
            pageSizeValue = 5
            cands = cands(12)
        }
        val ctrl = EngineController(fake)
        assertEquals(5, ctrl.pageSize)
        assertEquals(3, ctrl.candidatePageCount) // ⌈12/5⌉；写死 8 会得 2
        ctrl.nextPage()
        assertEquals(listOf("c5", "c6", "c7", "c8", "c9"), ctrl.pageCandidates)
        fake.selectResults[5] = "中" // 第 2 页首位 = 全局 5（写死 8 会去选全局 8）
        assertEquals("中", ctrl.selectFromPage(0))
    }

    // ---- 长按删用户词 ----

    @Test
    fun removeUserWordDeletesCandidateAndRefreshes() {
        val fake = FakeEngine().apply { cands = cands(3) }
        val ctrl = EngineController(fake)

        ctrl.removeUserWord(1)

        assertEquals(listOf("c1"), fake.removed)
        assertEquals(listOf("c0", "c2"), ctrl.candidates) // 候选栏刷新（词已不在）
    }

    @Test
    fun removeUserWordUsesPageIndexNotAbsoluteIndex() {
        // 下标语义与 selectFromPage 一致：第 2 页第 1 项是 c8，不是 c0
        val fake = FakeEngine().apply { cands = cands(20) }
        val ctrl = EngineController(fake)
        ctrl.nextPage()

        ctrl.removeUserWord(0)

        assertEquals(listOf("c8"), fake.removed)
    }

    @Test
    fun removeUserWordOutOfRangeIsNoOp() {
        val fake = FakeEngine().apply { cands = cands(2) }
        val ctrl = EngineController(fake)

        ctrl.removeUserWord(7) // 页内越界
        ctrl.removeUserWord(-1)
        assertEquals(emptyList<String>(), fake.removed)

        fake.cands = null // 无候选时也不许崩（下标取自控制器自己的候选表，故先 refresh 同步）
        ctrl.refresh()
        ctrl.removeUserWord(0)
        assertEquals(emptyList<String>(), fake.removed)

        fake.cands = cands(2)
        ctrl.refresh()
        ctrl.removeUserWord(0)
        assertEquals(listOf("c0"), fake.removed)
    }

    @Test
    fun removeUserWordSwallowsDeadLibraryError() {
        // 新增的 JNI 出口若未被 so 注册（RegisterNatives 缺失）会在调用点抛
        // UnsatisfiedLinkError —— 误触长按不该崩 IME，也不该谎报删除（候选保持原样）
        val fake = FakeEngine().apply {
            cands = cands(2)
            throwOnRemove = UnsatisfiedLinkError("so missing")
        }
        val ctrl = EngineController(fake)

        ctrl.removeUserWord(0) // 不抛

        assertEquals(listOf("c0", "c1"), ctrl.candidates)
    }

    // ---- 学习状态变更通知（落盘时机） ----

    @Test
    fun selectNotifiesLearnedOnlyWhenTextCommitted() {
        val fake = FakeEngine().apply {
            cands = cands(2)
            selectResults[0] = "中"
        }
        var learned = 0
        val ctrl = EngineController(fake) { learned++ }

        ctrl.select(0)
        assertEquals(1, learned)

        ctrl.select(9) // 越界 → 空串：引擎没改学习状态，别排一次无意义的落盘
        assertEquals(1, learned)
    }

    @Test
    fun inputSpaceNotifiesLearnedOnlyWhenTextCommitted() {
        // 拼音模式空格 = 选中首候选，同样改学习状态
        val fake = FakeEngine().apply { spaceResult = "你" }
        var learned = 0
        val ctrl = EngineController(fake) { learned++ }

        ctrl.inputSpace()
        assertEquals(1, learned)

        fake.spaceResult = "" // 英文模式空格只是提交 buffer，不学习
        ctrl.inputSpace()
        assertEquals(1, learned)
    }

    @Test
    fun typingDoesNotNotifyLearned() {
        // 敲键/退格/清空都不改学习状态：每次按键排一次落盘是纯浪费
        val fake = FakeEngine()
        var learned = 0
        val ctrl = EngineController(fake) { learned++ }

        ctrl.input("w")
        ctrl.backspace()
        ctrl.clear()

        assertEquals(0, learned)
    }

    @Test
    fun removeUserWordNotifiesLearned() {
        // 删词也改学习状态：不落盘的话下次启动它又被 import 回来
        val fake = FakeEngine().apply { cands = cands(2) }
        var learned = 0
        val ctrl = EngineController(fake) { learned++ }

        ctrl.removeUserWord(0)

        assertEquals(1, learned)
    }

    @Test
    fun learnerFlagReadsThroughToPetMood() {
        // 学习开关是宠物的表情输入：候选栏待命位的小欧靠它区分 IDLE / SLEEPY。
        // 设置页关掉开关后（同一个 Rust 单例），IME 下一次 refresh 必须跟着变 ——
        // 停在 IDLE 就是「明明不记事却笑嘻嘻」，正是 OpiPet 头注说要避免的撒谎。
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        assertTrue(ctrl.learnerEnabled)
        assertEquals(
            PetMood.IDLE,
            petMood(ctrl.buffer, ctrl.candidates.size, ctrl.learnerEnabled, ctrl.dictionaryDegraded),
        )

        fake.learnerOn = false
        ctrl.refresh()
        assertEquals(
            PetMood.SLEEPY,
            petMood(ctrl.buffer, ctrl.candidates.size, ctrl.learnerEnabled, ctrl.dictionaryDegraded),
        )
    }

    @Test
    fun dictionaryLoadFailureReadsThroughToPetMood() {
        // 词库降级的**唯一**真值是 EngineLoader.load(context) 的返回值（false = 回退内置
        // 35 词库）：引擎没有对应的 JNI 出口，宿主不回报的话 controller 的 degraded 恒为
        // 默认 false，petMood 的 DEGRADED 分支永远到不了（断天线就是死代码）。
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        assertFalse(ctrl.dictionaryDegraded)
        assertEquals(
            PetMood.IDLE,
            petMood(ctrl.buffer, ctrl.candidates.size, ctrl.learnerEnabled, ctrl.dictionaryDegraded),
        )

        ctrl.reportDictionaryLoad(false)
        assertTrue(ctrl.dictionaryDegraded)
        assertEquals(
            PetMood.DEGRADED,
            petMood(ctrl.buffer, ctrl.candidates.size, ctrl.learnerEnabled, ctrl.dictionaryDegraded),
        )

        // refresh 不许把它抹掉：真值只在装载那一刻拿得到，refresh 没有可重读的源；
        // 而每次按键都走一次 refresh —— 抹掉的话断天线只闪一帧，用户根本看不见。
        ctrl.refresh()
        assertTrue(ctrl.dictionaryDegraded)

        // 反向：后来的装载成功了，判定要跟着回到正常（以最近一次为准）
        ctrl.reportDictionaryLoad(true)
        assertFalse(ctrl.dictionaryDegraded)
        assertEquals(
            PetMood.IDLE,
            petMood(ctrl.buffer, ctrl.candidates.size, ctrl.learnerEnabled, ctrl.dictionaryDegraded),
        )
    }

    @Test
    fun switchSchemeWritesEngineAndRereads() {
        // 输入模式（2026-10-09）：控制器只做两件事 —— 写引擎（引擎侧清缓冲）+
        // 重读把真值同步回来（与 switchMode 同一条「单一状态源」约定）。
        val fake = FakeEngine()
        val ctrl = EngineController(fake)
        assertEquals(InputScheme.FULL, ctrl.inputScheme)
        ctrl.switchScheme(InputScheme.NINE)
        assertEquals(listOf(InputScheme.NINE.value), fake.schemeCalls)
        assertEquals(InputScheme.NINE, ctrl.inputScheme)
        ctrl.switchScheme(InputScheme.FULL)
        assertEquals(
            listOf(InputScheme.NINE.value, InputScheme.FULL.value),
            fake.schemeCalls,
        )
        assertEquals(InputScheme.FULL, ctrl.inputScheme)
    }

    @Test
    fun readingAndBufferAreSeparateExports() {
        // 两个出口各司其职（2026-10-09）：buffer = 缓冲本体（行为判定），reading = 显示
        // 读数（9 键 = 带分词读音）。9 键无候选时 reading 为空而 buffer 是数字串 ——
        // 谁也别拿对方当自己。
        val fake = FakeEngine().apply { buf = "999"; displayBuf = "ni'hao" }
        val ctrl = EngineController(fake)
        assertEquals("999", ctrl.buffer)
        assertEquals("ni'hao", ctrl.reading)
        fake.displayBuf = "" // 无候选
        fake.buf = "999"
        ctrl.refresh()
        assertEquals("", ctrl.reading)
        assertEquals("999", ctrl.buffer)
    }

    @Test
    fun pinnedReadingTogglesAndDiesWithTheBuffer() {
        // 钉读音（点左列拼音行，2026-10-09 用户裁决「不要直接确认」）：同值再点 = 解除；
        // 缓冲一变由 refresh 的看守清掉（引擎侧同样按缓冲校验，双保险）。
        val fake = FakeEngine().apply { buf = "64" }
        val ctrl = EngineController(fake)
        ctrl.togglePinnedReading("niu")
        assertEquals("niu", ctrl.pinnedReading)
        assertEquals(listOf("niu"), fake.pinCalls)
        ctrl.togglePinnedReading("niu") // 同一读音再点 = 解除
        assertEquals("", ctrl.pinnedReading)
        assertEquals(listOf("niu", ""), fake.pinCalls)
        ctrl.togglePinnedReading("ni")
        fake.buf = "6" // 缓冲一变
        ctrl.refresh()
        assertEquals("", ctrl.pinnedReading)
        assertEquals("", fake.pinCalls.last())
    }

    @Test
    fun readingReflectsTheLatestCandidatesFetchNotAStaleOne() {
        // 读数必须**最后读**（refresh 的读序契约）：真引擎的读数是 candidates() 的
        // 副产物、且与算它时的缓冲绑存（FakeEngine.readingModel 按此模拟）。先读
        // 读数再取候选 = 拿到空串或上一条缓冲的旧值 —— 2026-10-09 用户报障「确定
        // 候选词后左列不恢复标点」的 Kotlin 侧根因，这条把次序钉死。
        val fake = FakeEngine().apply { readingModel = { b -> "读($b)" } }
        val ctrl = EngineController(fake)
        ctrl.input("6")
        ctrl.input("4")
        assertEquals("组字中：读数与当前缓冲一致（不许慢一拍）", "读(64)", ctrl.reading)
        fake.selectResults[0] = "命"
        ctrl.select(0) // 提交：缓冲清空
        assertEquals("", ctrl.buffer)
        assertEquals("提交后读数必须立即归零（左列回标点）", "", ctrl.reading)
    }

    @Test
    fun bufferSyncedCallbackFiresAfterEveryRefresh() {
        // 组合串进字段（2026-10-10）的同步点：每次 refresh 收尾都要回调服务层
        //（服务层据此 setComposingText/finishComposingText）。回调次数 ≥ 动作次数即可，
        // 重点是从不调（那会让字段里的组合串原地冻结）。
        var synced = 0
        val ctrl = EngineController(FakeEngine(), onBufferSynced = { synced++ })
        ctrl.input("n")
        assertTrue("input 后应触发同步回调", synced > 0)
        val afterInput = synced
        ctrl.backspace()
        assertTrue("backspace 后也要触发（退格到空时要收口组合区）", synced > afterInput)
    }

    /** 编码提示（2026-10-14 接线）：只在五笔态 + 缓冲非空时问引擎，且每次刷新只问一次。 */
    @Test
    fun wubiHintOnlyInWubiSchemeWithBuffer() {
        // 非五笔态：不问引擎（那 O(26×前缀查询) 白花），值恒空。
        val pinyin = FakeEngine().apply { buf = "ni" }
        val c1 = EngineController(pinyin)
        assertEquals("", c1.wubiHint)
        assertEquals(0, pinyin.wubiNextKeysCalls)

        // 五笔 + 缓冲非空：读到提示。
        val fake = FakeEngine().apply {
            buf = "wqvb"
            schemeValue = 5
            wubiNextKeysValue = "asdf"
        }
        val c2 = EngineController(fake)
        assertEquals("asdf", c2.wubiHint)

        // 五笔 + 空缓冲：空串（没有「还能接什么」可言）。
        val empty = FakeEngine().apply {
            buf = ""
            schemeValue = 5
            wubiNextKeysValue = "asdf"
        }
        assertEquals("", EngineController(empty).wubiHint)
    }
}
