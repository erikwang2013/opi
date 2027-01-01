// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 跨设备传输运行时的 ArkTS 侧：复用 ClipSync 的唯一 opi-clip 句柄（端口 45888
// 只能绑一个节点），只把 transfer_* 事件投影成面板状态。生命周期沿用输入法扩展：
// 开关与内核都由 ClipSync 管，本模块不认识偏好、不单独起后台任务。
//
// 安全：文件发送只给已配对且已连接的对端（内核再校验一次）；文本/剪贴板走
// publish_text，内核只发给 trusted 会话；入站文件必须用户点「接收」才落盘。
// 不记录文件内容/文本内容，路径只用于展示与打开文件夹。

import * as I18n from './I18n';
import { utf8ByteLen } from './TextLimits';
import { Want } from '@kit.AbilityKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { InputMethodExtensionContext } from '@kit.IMEKit';
import opiime from 'libopiime.so';
import * as ClipSync from './ClipSync';
import * as SettingsStore from './SettingsStore';
import { ClipPeer } from './ClipTypes';
import {
  ClipTransfer, MAX_TRANSFER_RECORDS, TransferEvent, TransferPhase, formatTransferBytes,
  isFinishedPhase, parseTransferEvent, transferFilesJson
} from './TransferProtocol';
import { PreparedTransfer, TransferKind, cleanupStage, prepare, pruneStaging } from './TransferFiles';

const MAX_TEXT_CHARS: number = 256 * 1024;
const SAVE_DIR: string = 'Download/opi';

let ctx: InputMethodExtensionContext | null = null;
let transfers: ClipTransfer[] = [];
let message: string = '';
/** transferId → cache staging 目录；终态事件后删除。只在主线程访问。 */
let staged: Map<string, string> = new Map<string, string>();

// ---------------------------------------------------------------- 生命周期

export function init(context: InputMethodExtensionContext): void {
  ctx = context;
  pruneStaging(context);
  ClipSync.setEventSink(onEvent);
}

export function shutdown(): void {
  ClipSync.setEventSink(null);
  clearStages();
  transfers = [];
  message = '';
  ctx = null;
}

export function enabled(): boolean { return ClipSync.transferEnabled(); }

export function setEnabled(on: boolean): void {
  ClipSync.setTransferEnabled(on);
  message = '';
  if (!on) {
    cancelActive();
    clearStages();
    transfers = [];
  }
}

/** 关闭开关但剪贴板仍让内核运行时，主动取消未完成的收发，避免无 UI 状态下继续落盘。 */
function cancelActive(): void {
  const handle: number = ClipSync.handleValue();
  if (handle === 0) {
    return;
  }
  for (let i = 0; i < transfers.length; i++) {
    const phase: TransferPhase = transfers[i].phase;
    if (phase === TransferPhase.Offered || phase === TransferPhase.Active) {
      opiime.clipCancelTransfer(handle, transfers[i].id);
    }
  }
}

// ---------------------------------------------------------------- 只读投影

export function list(): ClipTransfer[] { return transfers; }
export function feedback(): string { return message; }
export function hasFinished(): boolean {
  for (let i = 0; i < transfers.length; i++) {
    if (isFinishedPhase(transfers[i].phase)) {
      return true;
    }
  }
  return false;
}
/** 清掉已结束（完成/失败/取消）的传输记录；进行中与待接收的保留。 */
export function clearFinished(): void {
  for (let i = transfers.length - 1; i >= 0; i--) {
    if (isFinishedPhase(transfers[i].phase)) {
      transfers.splice(i, 1);
    }
  }
}
export function hasTrustedPeer(): boolean {
  const peers: ClipPeer[] = ClipSync.peerList();
  for (let i = 0; i < peers.length; i++) {
    if (peers[i].trusted) {
      return true;
    }
  }
  return false;
}

/** 用户填的接收子目录：去掉首尾斜杠、反斜杠归一；空 = 默认。 */
export function normalizeSaveSubdir(raw: string): string {
  return raw.trim().replace(/\\/g, '/').replace(/^\/+|\/+$/g, '');
}

/** '' = 合法；非空 = 给用户看的原因（禁止 . / .. 逃出沙箱）。 */
export function saveSubdirError(raw: string): string {
  const t: string = raw.trim();
  if (t.length === 0) {
    return '';
  }
  if (t.length > 80) {
    return 'Subfolder must be at most 80 characters';
  }
  const norm: string = normalizeSaveSubdir(t);
  if (norm.length === 0) {
    return '';
  }
  const parts: string[] = norm.split('/');
  for (let i = 0; i < parts.length; i++) {
    if (parts[i].length === 0 || parts[i] === '.' || parts[i] === '..') {
      return 'Subfolder cannot contain . or ..';
    }
  }
  return '';
}

/** 入站文件落点：应用沙箱 Download/opi[/子目录]（不申请公共 Downloads 写权限）。 */
export function saveDir(): string {
  if (ctx === null) {
    return '';
  }
  const raw: string = SettingsStore.load().transferSaveSubdir;
  const sub: string = saveSubdirError(raw).length === 0 ? normalizeSaveSubdir(raw) : '';
  return sub.length === 0 ? `${ctx.filesDir}/${SAVE_DIR}` : `${ctx.filesDir}/${SAVE_DIR}/${sub}`;
}

// ---------------------------------------------------------------- 发送

function peerById(instanceId: string): ClipPeer | null {
  const peers: ClipPeer[] = ClipSync.peerList();
  for (let i = 0; i < peers.length; i++) {
    if (peers[i].instanceId === instanceId) {
      return peers[i];
    }
  }
  return null;
}

function peerName(instanceId: string): string {
  const peer: ClipPeer | null = peerById(instanceId);
  if (peer !== null) {
    return peer.name.length > 0 ? peer.name : instanceId.substring(0, 8);
  }
  return instanceId.substring(0, 8);
}

function clipError(fallback: string): string {
  const text: string = opiime.clipLastError();
  return text.length > 0 ? text : fallback;
}

function errorText(e: Error): string {
  const text: string = typeof e.message === 'string' ? e.message : '';
  return text.length > 0 ? text : 'Selecting the target folder failed';
}

function sleep(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void) => {
    setTimeout(resolve, ms);
  });
}

/** picker 期间输入会话可能结束、内核被停；回来后最多等 10 秒重新发现并连上对端。 */
async function waitConnected(peerId: string): Promise<boolean> {
  for (let i = 0; i < 40; i++) {
    const peer: ClipPeer | null = peerById(peerId);
    if (peer !== null && peer.trusted && peer.connected) {
      return true;
    }
    await sleep(250);
  }
  return false;
}

/** 选择并发送文件/文件夹/媒体；peerId 必须来自传输面板当前选中的设备。 */
export async function sendPicked(kind: TransferKind, peerId: string): Promise<void> {
  if (ctx === null) {
    message = 'Input method not ready; reopen the keyboard';
    return;
  }
  const peer: ClipPeer | null = peerById(peerId);
  if (peer === null || !peer.trusted || !peer.connected) {
    message = 'Select a paired connected device first';
    return;
  }
  if (ClipSync.handleValue() === 0) {
    message = 'Transfer engine is not running; reopen the keyboard';
    return;
  }
  let prepared: PreparedTransfer;
  try {
    prepared = await prepare(ctx, kind);
  } catch (e) {
    message = errorText(e as Error);
    return;
  }
  // 系统 picker 可能让输入法会话结束：内核停了就用原上下文重启，并等对端重新连上。
  if (!ClipSync.ensureStarted()) {
    cleanupStage(prepared.stageDir);
    message = 'Transfer engine is not running; reopen the keyboard';
    return;
  }
  if (!(await waitConnected(peerId))) {
    cleanupStage(prepared.stageDir);
    message = 'Device connection lost; select a device to send again';
    return;
  }
  const id: string = opiime.clipSendFiles(
    ClipSync.handleValue(), peer.instanceId, transferFilesJson(prepared.specs));
  if (id.length === 0) {
    cleanupStage(prepared.stageDir);
    message = clipError('Send failed');
    return;
  }
  staged.set(id, prepared.stageDir);
  message = I18n.t('Sending ') + `${prepared.entries.length}` + I18n.t(' items to ') + peerName(peer.instanceId);
}

/** 只和选中设备收发文本/剪贴板；空串 = 全部已配对设备。 */
export function setTextRoutes(peerId: string): void {
  const handle: number = ClipSync.handleValue();
  if (handle === 0) {
    return;
  }
  opiime.clipSetTextRoutes(handle, peerId, peerId);
}

/** 文本与剪贴板走 publish_text：内核只发给已配对会话（未配对设备根本不建会话）。 */
export function sendText(text: string): void {
  if (text.length === 0) {
    message = 'Text is empty';
    return;
  }
  if (utf8ByteLen(text) > MAX_TEXT_CHARS) {
    message = 'Text exceeds the 256 KiB limit';
    return;
  }
  if (!hasTrustedPeer()) {
    message = 'No paired devices; complete numeric pairing in Settings first';
    return;
  }
  const handle: number = ClipSync.handleValue();
  if (handle === 0) {
    message = 'Transfer engine is not running; reopen the keyboard';
    return;
  }
  const code: number = opiime.clipLocalText(handle, text);
  if (code < 0) {
    message = clipError('Text send failed');
  } else if (code === 1) {
    message = 'Same content as last send; suppressed by loop prevention';
  } else {
    message = I18n.t('Sent ') + `${text.length}` + I18n.t(' characters (paired devices only; content not shown or logged)');
  }
}

export function sendClipboard(): void {
  if (!hasTrustedPeer()) {
    message = 'No paired devices; complete numeric pairing in Settings first';
    return;
  }
  message = ClipSync.publishClipboardNow();
}

// ---------------------------------------------------------------- 接收 / 取消

export function respond(transferId: string, accept: boolean): void {
  if (ctx === null) {
    message = 'Input method not ready';
    return;
  }
  const handle: number = ClipSync.handleValue();
  if (handle === 0) {
    message = 'Transfer engine is not running; reopen the keyboard';
    return;
  }
  let dir: string = '';
  if (accept) {
    dir = saveDir();
    try {
      fileIo.mkdirSync(dir, true);
    } catch (e) {
      try {
        if (!fileIo.statSync(dir).isDirectory()) {
          message = 'Cannot create receive folder';
          return;
        }
      } catch (ignored) {
        message = 'Cannot create receive folder';
        return;
      }
    }
  }
  if (!opiime.clipRespondTransfer(handle, transferId, accept, dir)) {
    message = clipError('Failed to respond to transfer');
    return;
  }
  message = '';
  updatePhase(transferId, accept ? TransferPhase.Active : TransferPhase.Canceled, dir, '');
}

export function cancel(transferId: string): void {
  const handle: number = ClipSync.handleValue();
  if (handle === 0 || !opiime.clipCancelTransfer(handle, transferId)) {
    message = handle === 0 ? 'Transfer engine is not running' : clipError('Cancel transfer failed');
  }
}

/** 尝试交给系统文件管理器；IME 扩展可能被限制拉起第三方应用，失败就显示路径。 */
export function openFolder(dir: string): string {
  const note: string = I18n.t('Saved to: ') + dir;
  if (ctx === null || dir.length === 0) {
    return note;
  }
  const want: Want = {
    action: 'ohos.want.action.viewData',
    uri: fileUri.getUriFromPath(dir),
    type: 'application/x-directory',
  };
  try {
    ctx.startAbility(want).catch((e: Error) => {
      console.error(`[opi] failed to open receive folder: ${e.message}`);
    });
  } catch (e) {
    console.error('[opi] open receive folder call failed');
  }
  return note;
}

// ---------------------------------------------------------------- 事件

function clearStages(): void {
  staged.forEach((dir: string) => {
    cleanupStage(dir);
  });
  staged.clear();
}

function updatePhase(transferId: string, phase: TransferPhase, savedDir: string, reason: string): void {
  for (let i = 0; i < transfers.length; i++) {
    if (transfers[i].id === transferId) {
      const old: ClipTransfer = transfers[i];
      transfers[i] = {
        id: old.id, instanceId: old.instanceId, peerName: old.peerName,
        outgoing: old.outgoing, files: old.files, totalBytes: old.totalBytes,
        transferredBytes: old.transferredBytes, fileIndex: old.fileIndex,
        fileCount: old.fileCount, phase: phase,
        savedDir: savedDir.length > 0 ? savedDir : old.savedDir, reason: reason,
      };
      return;
    }
  }
}

function pruneIfNeeded(): void {
  if (transfers.length < MAX_TRANSFER_RECORDS) {
    return;
  }
  for (let i = 0; i < transfers.length; i++) {
    if (isFinishedPhase(transfers[i].phase)) {
      transfers.splice(i, 1);
      return;
    }
  }
  transfers.splice(0, 1);
}

function upsertOffer(ev: TransferEvent): void {
  for (let i = 0; i < transfers.length; i++) {
    if (transfers[i].id === ev.transferId) {
      return;
    }
  }
  pruneIfNeeded();
  transfers.push({
    id: ev.transferId,
    instanceId: ev.instanceId,
    peerName: peerName(ev.instanceId),
    outgoing: ev.outgoing,
    files: ev.files,
    totalBytes: ev.totalBytes,
    transferredBytes: 0,
    fileIndex: 0,
    fileCount: ev.files.length,
    phase: ev.outgoing ? TransferPhase.Active : TransferPhase.Offered,
    savedDir: '',
    reason: '',
  });
  if (!ev.outgoing) {
    message = I18n.t('Transfer request from %s').replace('%s', peerName(ev.instanceId));
  }
}

function onEvent(json: string): void {
  // 开关关闭后内核可能仍为剪贴板运行；此时不得再收传输事件（图标已隐藏，无法答复）。
  if (!ClipSync.transferEnabled()) {
    return;
  }
  if (json.length === 0) {
    interruptActive();
    return;
  }
  const ev: TransferEvent | null = parseTransferEvent(json);
  if (ev === null) {
    return;
  }
  if (ev.type === 'transfer_offer') {
    upsertOffer(ev);
    if (!ev.outgoing && SettingsStore.load().transferAutoAccept) { respond(ev.transferId, true); }
    return;
  }
  if (ev.type === 'transfer_progress') {
    for (let i = 0; i < transfers.length; i++) {
      if (transfers[i].id !== ev.transferId) {
        continue;
      }
      const old: ClipTransfer = transfers[i];
      transfers[i] = {
        id: old.id, instanceId: old.instanceId, peerName: old.peerName,
        outgoing: old.outgoing, files: old.files,
        totalBytes: ev.totalBytes, transferredBytes: ev.transferredBytes,
        fileIndex: ev.fileIndex, fileCount: ev.fileCount,
        phase: TransferPhase.Active, savedDir: old.savedDir, reason: '',
      };
      return;
    }
    return;
  }
  if (ev.type === 'transfer_completed') {
    cleanupByTransfer(ev.transferId);
    updatePhase(ev.transferId, TransferPhase.Completed, ev.savedDir, '');
    message = '';
    return;
  }
  if (ev.type === 'transfer_failed') {
    cleanupByTransfer(ev.transferId);
    updatePhase(ev.transferId, TransferPhase.Failed, '', ev.reason);
    return;
  }
  if (ev.type === 'transfer_canceled') {
    cleanupByTransfer(ev.transferId);
    updatePhase(ev.transferId, TransferPhase.Canceled, '', '');
  }
}

function cleanupByTransfer(transferId: string): void {
  const dir: string | undefined = staged.get(transferId);
  if (dir !== undefined) {
    cleanupStage(dir);
    staged.delete(transferId);
  }
}

/** 键盘收起 = 内核停：未完成的传输不会再有事件，标失败并清缓存（保留已完成记录）。 */
function interruptActive(): void {
  for (let i = 0; i < transfers.length; i++) {
    const t: ClipTransfer = transfers[i];
    if (t.phase === TransferPhase.Offered || t.phase === TransferPhase.Active) {
      transfers[i] = {
        id: t.id, instanceId: t.instanceId, peerName: t.peerName,
        outgoing: t.outgoing, files: t.files, totalBytes: t.totalBytes,
        transferredBytes: t.transferredBytes, fileIndex: t.fileIndex,
        fileCount: t.fileCount, phase: TransferPhase.Failed,
        savedDir: t.savedDir, reason: t.outgoing ? 'Keyboard session ended' : 'Connection closed',
      };
    }
  }
  clearStages();
}

/** 面板进度文案（不显示文件内容）。 */
export function progressText(t: ClipTransfer): string {
  const total: number = t.totalBytes;
  const percent: number = total > 0
    ? Math.max(0, Math.min(100, Math.floor(t.transferredBytes * 100 / total))) : 0;
  const filePart: string = t.fileCount > 0
    ? ' · ' + I18n.t('File ') + `${Math.max(0, t.fileIndex) + 1}/${t.fileCount}` : '';
  return `${percent}% · ${formatTransferBytes(t.transferredBytes)} / ${formatTransferBytes(total)}${filePart}`;
}
