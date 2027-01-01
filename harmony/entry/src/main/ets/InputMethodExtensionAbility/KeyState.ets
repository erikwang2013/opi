// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 按键修饰态与英文直提判据（从 KeyboardController.ets 拆出守 500 行门禁）。

import * as OpiEngine from './OpiEngine';
import { OpiMode, OpiShift } from './OpiEngine';
import * as KeyboardModes from './KeyboardModes';

/** 当前 ⇧ 是否点亮（供按键高亮 + 送进 states）。 */
export function shiftStates(): number {
  return OpiEngine.shiftState() === OpiShift.Off ? 0 : OpiEngine.STATE_SHIFT;
}

/** 英文 pro 关 = 字母直提（不经过引擎，Android 的直接输出档）。 */
export function englishDirect(): boolean {
  return OpiEngine.mode() === OpiMode.English && !KeyboardModes.englishProEnabled();
}
