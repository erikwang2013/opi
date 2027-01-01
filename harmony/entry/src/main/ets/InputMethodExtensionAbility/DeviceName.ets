// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 传输设备名规则（从 ClipSync 拆出守 500 行）：只允许中文、英文字母、数字、
// 短横线（- －）和下划线（_ ＿）；系统默认名先清洗，绝不把空格/其他标点带进广播。

import { deviceInfo } from '@kit.BasicServicesKit';
import * as SettingsStore from './SettingsStore';
import { utf8ByteLen } from './TextLimits';

function allowedDeviceChar(code: number): boolean {
  return (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122)
    || code === 0x2D || code === 0xFF0D || code === 0x5F || code === 0xFF3F
    || (code >= 0x3400 && code <= 0x4DBF) || (code >= 0x4E00 && code <= 0x9FFF)
    || (code >= 0x20000 && code <= 0x2FA1F) || (code >= 0xF900 && code <= 0xFAFF);
}

function codePointAt(text: string, i: number): number {
  const hi: number = text.charCodeAt(i);
  if (hi >= 0xD800 && hi <= 0xDBFF && i + 1 < text.length) {
    const lo: number = text.charCodeAt(i + 1);
    if (lo >= 0xDC00 && lo <= 0xDFFF) {
      return (hi - 0xD800) * 0x400 + (lo - 0xDC00) + 0x10000;
    }
  }
  return hi;
}

function utf8Len(text: string): number {
  return utf8ByteLen(text);
}

export function validDeviceName(name: string): boolean {
  if (name.length === 0 || utf8Len(name) > 64) {
    return false;
  }
  for (let i = 0; i < name.length; i++) {
    const cp: number = codePointAt(name, i);
    if (cp > 0xFFFF) {
      i++;
    }
    if (!allowedDeviceChar(cp)) {
      return false;
    }
  }
  return true;
}

function sanitizeDeviceName(raw: string): string {
  let out: string = '';
  for (let i = 0; i < raw.length; i++) {
    const cp: number = codePointAt(raw, i);
    const width: number = cp > 0xFFFF ? 2 : 1;
    if (allowedDeviceChar(cp)) {
      const piece: string = raw.substring(i, i + width);
      if (utf8Len(out + piece) > 64) {
        break;
      }
      out += piece;
    }
    if (width === 2) {
      i++;
    }
  }
  return out;
}

/** 空串 = 可用；非空 = 给用户看的原因。 */
export function deviceNameError(name: string): string {
  const t: string = name.trim();
  if (t.length === 0) {
    return '';
  }
  if (utf8Len(t) > 64) {
    return 'Up to 64 bytes (about 21 Chinese characters)';
  }
  return validDeviceName(t) ? ''
    : 'Use only Chinese characters, ASCII letters, digits, hyphens (- －) and underscores (_ ＿); spaces and other symbols are not allowed';
}

export function deviceName(): string {
  const custom: string = SettingsStore.load().clipDeviceName.trim();
  if (validDeviceName(custom)) {
    return custom;
  }
  let name: string = '';
  try {
    name = sanitizeDeviceName(deviceInfo.marketName);
  } catch (e) {
    name = '';
  }
  return name.length === 0 ? 'HarmonyOS' : name;
}
