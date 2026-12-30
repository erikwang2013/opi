// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 五笔 86 每键主字根（键面提示与输入预览共用；与 Android keyboard/WubiRoots.kt 同步）。
// shortcut: 只录 86 主字根；切到 98 方案时个别键位不同，需要时再补 98 表。

const WUBI86_MAIN_ROOTS: Record<string, string> = {
  'q': '金', 'w': '人', 'e': '月', 'r': '白', 't': '禾',
  'y': '言', 'u': '立', 'i': '水', 'o': '火', 'p': '之',
  'a': '工', 's': '木', 'd': '大', 'f': '土', 'g': '王',
  'h': '目', 'j': '日', 'k': '口', 'l': '田',
  'x': '纟', 'c': '又', 'v': '女', 'b': '子', 'n': '已', 'm': '山',
};

/** 键字母 → 主字根；非 a-z（或 z 万能键）→ 空串。 */
export function wubiRootHint(ch: string): string {
  const root: string | undefined = WUBI86_MAIN_ROOTS[ch.toLowerCase()];
  return root !== undefined ? root : '';
}

/** 把五笔码串逐键换成主字根并用空格分隔；认不得的字符原样保留。 */
export function wubiRootsText(code: string): string {
  let out: string = '';
  for (let i = 0; i < code.length; i++) {
    if (i > 0) {
      out += ' ';
    }
    const ch: string = code.charAt(i);
    const root: string | undefined = WUBI86_MAIN_ROOTS[ch.toLowerCase()];
    out += root !== undefined ? root : ch;
  }
  return out;
}
