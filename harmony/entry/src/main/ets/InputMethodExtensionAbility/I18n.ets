// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页的中英语言层（2026-11-02）。只翻译这两类页面，键面与候选保持原样。
// 翻译表内嵌自 shared/i18n/en-zh.tsv（鸿蒙端没有运行时读 tsv 的通道）；查表顺序与
// Android/桌面一致：精确匹配 → 最长前缀匹配，查不到保留原文（宁可半句中文，不显示空串）。
//
// 语言态放 AppStorage 'opiLang'（0=中文，1=英文），落盘走 SettingsStore；页面用
// @StorageLink('opiLang') 订阅，切换后当帧重渲染。ensureLanguage() 在面板
// aboutToAppear 首次调用，从偏好灌入 AppStorage（设置页出现前 SettingsStore 已 init）。

import * as SettingsStore from './SettingsStore';
import { Palette, paletteFor } from './Palette';




import { I18N_TABLE_A } from './I18nTableA';
import { I18N_TABLE_B } from './I18nTableB';
import { I18N_TABLE_C } from './I18nTableC';
import { I18N_TABLE_D } from './I18nTableD';
import { I18N_TABLE_E } from './I18nTableE';
import { I18N_TABLE_F } from './I18nTableF';

export const LANG_KEY: string = 'opiLang';

const TABLE: string = I18N_TABLE_A + I18N_TABLE_B + I18N_TABLE_C + I18N_TABLE_D + I18N_TABLE_E + I18N_TABLE_F;









interface LangPair {
  en: string;
  zh: string;
}

interface LangTemplate {
  en: string;
  zh: string;
  enParts: string[];
  zhParts: string[];
}

function parsePairs(text: string): LangPair[] {
  const out: LangPair[] = [];
  const lines: string[] = text.split('\n');
  for (let i = 0; i < lines.length; i++) {
    const line: string = lines[i];
    const tab: number = line.indexOf('\t');
    if (tab <= 0) {
      continue;
    }
    out.push({ en: line.substring(0, tab), zh: line.substring(tab + 1) });
  }
  return out;
}

function hasAsciiLetter(s: string): boolean {
  for (let i = 0; i < s.length; i++) {
    const c: string = s.charAt(i);
    if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) {
      return true;
    }
  }
  return false;
}

const pairs: LangPair[] = parsePairs(TABLE);
const enToZh: Map<string, string> = new Map<string, string>();
const zhToEn: Map<string, string> = new Map<string, string>();
for (let i = 0; i < pairs.length; i++) {
  const p: LangPair = pairs[i];
  zhToEn.set(p.zh, p.en);
  if (p.en.length >= 2 && hasAsciiLetter(p.en) && !enToZh.has(p.en)) {
    enToZh.set(p.en, p.zh);
  }
}
const templates: LangTemplate[] = [];
for (let i = 0; i < pairs.length; i++) {
  const p: LangPair = pairs[i];
  if (p.en.indexOf('%s') < 0) {
    continue;
  }
  const enParts: string[] = p.en.split('%s');
  const zhParts: string[] = p.zh.split('%s');
  if (enParts.length === zhParts.length) {
    templates.push({ en: p.en, zh: p.zh, enParts: enParts, zhParts: zhParts });
  }
}
function templateFixedLen(tpl: LangTemplate): number {
  return tpl.zh.split('%s').join('').length;
}
templates.sort((a: LangTemplate, b: LangTemplate): number =>
  templateFixedLen(b) - templateFixedLen(a));
const zhPrefixes: string[] = [];
const enPrefixes: string[] = [];
zhToEn.forEach((_v: string, k: string) => {
  if (k.length >= 2) {
    zhPrefixes.push(k);
  }
});
zhPrefixes.sort((a: string, b: string): number => b.length - a.length);
enToZh.forEach((_v: string, k: string) => {
  if (k.length >= 2) {
    enPrefixes.push(k);
  }
});
enPrefixes.sort((a: string, b: string): number => b.length - a.length);

function captureParts(parts: string[], text: string): string[] | null {
  if (parts.length === 1) {
    return text === parts[0] ? [] : null;
  }
  if (!text.startsWith(parts[0])) {
    return null;
  }
  let idx: number = parts[0].length;
  const caps: string[] = [];
  for (let i = 1; i < parts.length; i++) {
    const part: string = parts[i];
    if (i === parts.length - 1) {
      if (!text.endsWith(part) || text.length - part.length < idx) {
        return null;
      }
      caps.push(text.substring(idx, text.length - part.length));
    } else {
      const j: number = text.indexOf(part, idx);
      if (j < 0) {
        return null;
      }
      caps.push(text.substring(idx, j));
      idx = j + part.length;
    }
  }
  return caps;
}

function fillTemplate(template: string, caps: string[]): string {
  let out: string = template;
  for (let i = 0; i < caps.length; i++) {
    const at: number = out.indexOf('%s');
    if (at < 0) {
      break;
    }
    out = out.substring(0, at) + caps[i] + out.substring(at + 2);
  }
  return out;
}

/** 英文键/旧中文文案双向查表：英文界面返回英文，中文界面返回中文。 */
export function t(text: string): string {
  if (text.length === 0) {
    return text;
  }
  const englishNow: boolean = AppStorage.get<number>(LANG_KEY) === 1;
  if (englishNow) {
    const hit: string | undefined = zhToEn.get(text);
    if (hit !== undefined) {
      return hit;
    }
    for (let i = 0; i < templates.length; i++) {
      const tpl: LangTemplate = templates[i];
      const caps: string[] | null = captureParts(tpl.zhParts, text);
      if (caps !== null) {
        return fillTemplate(tpl.en, caps);
      }
    }
    for (let i = 0; i < zhPrefixes.length; i++) {
      const key: string = zhPrefixes[i];
      if (text.startsWith(key)) {
        const en: string | undefined = zhToEn.get(key);
        if (en !== undefined) {
          return en + text.substring(key.length);
        }
      }
    }
    return text;
  }
  const hit: string | undefined = enToZh.get(text);
  if (hit !== undefined) {
    return hit;
  }
  for (let i = 0; i < templates.length; i++) {
    const tpl: LangTemplate = templates[i];
    const caps: string[] | null = captureParts(tpl.enParts, text);
    if (caps !== null) {
      return fillTemplate(tpl.zh, caps);
    }
  }
  for (let i = 0; i < enPrefixes.length; i++) {
    const key: string = enPrefixes[i];
    if (text.startsWith(key)) {
      const zh: string | undefined = enToZh.get(key);
      if (zh !== undefined) {
        return zh + text.substring(key.length);
      }
    }
  }
  return text;
}

let ensured: boolean = false;

/** 首次进设置/关于页：把落盘语言灌进 AppStorage（之后切换即时生效并落盘）。 */
export function ensureLanguage(): void {
  if (ensured) {
    return;
  }
  ensured = true;
  AppStorage.setOrCreate<number>(LANG_KEY, SettingsStore.load().lang === 1 ? 1 : 0);
}

export function setLanguage(lang: number): void {
  const value: number = lang === 1 ? 1 : 0;
  AppStorage.setOrCreate<number>(LANG_KEY, value);
  SettingsStore.saveLanguage(value);
}

/** 设置页/关于页顶部的中英切换行；选中项加粗并用强调色。 */
@Component
export struct LanguageRow {
  @StorageLink('opiLang') lang: number = 0;
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  @Builder
  Choice(label: string, value: number) {
    Text(label)
      .fontSize(this.elder === 1 ? 15 : 13)
      .fontWeight(this.lang === value ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.lang === value ? this.pal().accent : this.pal().dimFg)
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .onClick(() => {
        setLanguage(value);
      })
  }

  build() {
    Row() {
      Text(t('Interface language'))
        .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
        .layoutWeight(1)
      this.Choice('Chinese', 0)
      this.Choice('English', 1)
    }
    .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
  }
}
