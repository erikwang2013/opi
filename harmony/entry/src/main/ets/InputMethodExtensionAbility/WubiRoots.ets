// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 五笔 86 每键键面字根（最多 4 个代表字根，首字为主字根；键面提示与输入预览共用；
// 与 Android keyboard/WubiRoots.kt 同步）。
// shortcut: 只录 86 字根；切到 98 方案时个别键位不同，需要时再补 98 表。

const WUBI86_KEY_ROOTS: Record<string, string> = {
  'q': '金勺儿夕', 'w': '人八亻', 'e': '月彡乃用', 'r': '白手斤扌', 't': '禾竹攵彳',
  'y': '言文方广', 'u': '立辛六门', 'i': '水氵小', 'o': '火业灬米', 'p': '之宀辶礻',
  'a': '工戈艹七', 's': '木丁西', 'd': '大犬三羊', 'f': '土士二干', 'g': '王五一戋',
  'h': '目具上止', 'j': '日早刂虫', 'k': '口川', 'l': '田甲四车',
  'x': '纟弓匕幺', 'c': '又巴马厶', 'v': '女刀九臼', 'b': '子耳了也', 'n': '已己尸心', 'm': '山由贝几',
};

/** 五笔 86 每键**全部字根**（长按选字根弹层用，2027-01-01；与 Android/iOS 同步）。 */
const WUBI86_ALL_ROOTS: Record<string, string> = {
  'q': '金钅勺儿夕犭勹鱼氏', 'w': '人八亻癶', 'e': '月彡乃用豕爫豸舟',
  'r': '白手斤扌龵', 't': '禾竹攵彳丿夂',
  'y': '言讠文方广亠丶', 'u': '立辛六门疒丷丬', 'i': '水氵小⺌兴',
  'o': '火灬业米', 'p': '之辶宀冖廴礻衤',
  'a': '工戈艹匚七廾廿', 's': '木丁西朩', 'd': '大犬三羊古石厂丆ナ',
  'f': '土士二干十寸雨革', 'g': '王五一戋龶',
  'h': '目具上止卜虍皮', 'j': '日曰早刂虫リ', 'k': '口川卄',
  'l': '田甲囗四车力皿',
  'x': '纟弓匕幺母', 'c': '又巴马厶', 'v': '女刀九臼彐',
  'b': '子耳了也阝卩凵', 'n': '已己巳尸心忄羽乙', 'm': '山由贝冂几',
};

/** 键字母 → 键面字根；非 a-z（或 z 万能键）→ 空串。 */
export function wubiRootHint(ch: string): string {
  const roots: string | undefined = WUBI86_KEY_ROOTS[ch.toLowerCase()];
  return roots !== undefined ? roots : '';
}

/** 键字母 → 该键全部字根（长按选择弹层）；非 a-z 或 z → 空数组。 */
export function wubiAllRoots(ch: string): string[] {
  const roots: string | undefined = WUBI86_ALL_ROOTS[ch.toLowerCase()];
  if (roots === undefined) {
    return [];
  }
  const out: string[] = [];
  for (let i = 0; i < roots.length; i++) {
    out.push(roots.charAt(i));
  }
  return out;
}

/** 把五笔码串逐键换成主字根（字根首字）并用空格分隔；认不得的字符原样保留。 */
export function wubiRootsText(code: string): string {
  let out: string = '';
  for (let i = 0; i < code.length; i++) {
    if (i > 0) {
      out += ' ';
    }
    const ch: string = code.charAt(i);
    const roots: string | undefined = WUBI86_KEY_ROOTS[ch.toLowerCase()];
    out += roots !== undefined ? roots.charAt(0) : ch;
  }
  return out;
}
