// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 跨设备剪贴板运行时不 (opi-clip 的 ArkTS 侧)。只在输入会话可见时运行，默认关闭。
// 句柄按创建线程校验：create/poll/stop/destroy 全部在 ArkTS 主线程，轮询用
// setInterval + pollEvent(handle, 0)，绝不在 UI 线程传 timeout > 0。
// 安全：不记录内容、不自动粘贴、不自动打开链接；身份/信任文件在 ctx.filesDir/clip。

import { t } from './I18n';
import { utf8ByteLen } from './TextLimits';
import { common } from '@kit.AbilityKit';
import opiime from 'libopiime.so';
import { ClipboardAdapter } from './ClipboardAdapter';
import * as DeviceName from './DeviceName';
import * as SettingsStore from './SettingsStore';
import {
  ClipConfig, ClipPairingPrompt, ClipPeer, ClipStatus, parsePeerJson, parseStatusJson
} from './ClipTypes';

const DISCOVERY_PORT: number = 45888;
const POLL_MS: number = 200;
/** 空闲多少轮刷一次 peers/status（发现/离线事件偶尔会丢）。 */
const REFRESH_EVERY_POLLS: number = 8;
/** 内核按 UTF-8 字节限 256 KiB；这里按 UTF-16 字符数近似挡。 */
const MAX_TEXT_CHARS: number = 256 * 1024;

// 类型/JSON 形状在 ClipTypes.ets（真源 crates/opi-ffi/src/cabi_clip/encode.rs）。

interface RawEvent {
  type?: string;
  instance_id?: string;
  name?: string;
  sas?: string;
  incoming?: boolean;
  trusted?: boolean;
  reason?: string | null;
  text?: string;
  message?: string;
}

let started: boolean = false;
let handle: number = 0;
let pollTimer: number = -1;
let stopTimer: number = -1;
let idlePolls: number = 0;
let adapter: ClipboardAdapter | null = null;
let activeCtx: common.Context | null = null;
let prefLoaded: boolean = false;
let prefEnabled: boolean = false;
let transferLoaded: boolean = false;
let transferPref: boolean = false;
/** 传输事件接收器（TransferSync 注册；避免 ClipSync ↔ TransferSync 互相 import）。 */
let eventSink: ((json: string) => void) | null = null;

let peers: ClipPeer[] = [];
let status: ClipStatus | null = null;
let pairingPrompt: ClipPairingPrompt | null = null;
let lastSource: string = '';
let lastPairing: string = '';
let lastError: string = '';
let readLimited: boolean = false;

// ---------------------------------------------------------------- 只读投影

export function isRunning(): boolean { return started && handle !== 0; }
/** 传输出口复用同一个句柄；调用方必须留在主线程（Rust 按创建线程校验）。 */
export function handleValue(): number { return handle; }
/** TransferSync 注册传输事件接收器；空串 = 内核已停（标记未完成传输中断）。 */
export function setEventSink(sink: ((json: string) => void) | null): void { eventSink = sink; }
export function peerList(): ClipPeer[] { return peers; }
export function currentStatus(): ClipStatus | null { return status; }
export function prompt(): ClipPairingPrompt | null { return pairingPrompt; }
/** 上次远端内容的来源设备名（只记来源，不记内容）。 */
export function sourceDevice(): string { return lastSource; }
export function pairingResult(): string { return lastPairing; }
export function errorText(): string { return lastError; }
/** 后台读剪贴板被系统限制（需要用户点 PasteButton 手动同步）。 */
export function isReadLimited(): boolean { return readLimited; }

// ---------------------------------------------------------------- 生命周期

/** 开关持久化在 SettingsStore；缺省关闭。 */
export function sharingEnabled(): boolean {
  if (!prefLoaded) {
    prefEnabled = SettingsStore.load().clipEnabled;
    prefLoaded = true;
  }
  return prefEnabled;
}

/** 跨设备传输开关：默认关闭；与剪贴板开关共用同一个 opi-clip 实例（端口 45888 只能一个）。 */
export function transferEnabled(): boolean {
  if (!transferLoaded) {
    transferPref = SettingsStore.load().transferEnabled;
    transferLoaded = true;
  }
  return transferPref;
}

export function setTransferEnabled(on: boolean): void {
  transferPref = on;
  transferLoaded = true;
  SettingsStore.saveBool(SettingsStore.BOOL_TRANSFER, on);
  if (!on && !sharingEnabled()) {
    stopNow();
  } else if (on && activeCtx !== null) {
    start(activeCtx);
  }
}

/** 设置页剪贴板开关：立即落盘；传输还开着就别停内核。 */
export function setEnabled(on: boolean): void {
  prefEnabled = on;
  prefLoaded = true;
  SettingsStore.saveBool(SettingsStore.BOOL_CLIP, on);
  if (!on) {
    if (!transferEnabled()) {
      stopNow();
    }
  } else if (activeCtx !== null) {
    start(activeCtx);
  }
}

/** 保存并（运行中）重启内核，让 beacon/握手用新名字。返回空串 = 成功。 */
export function setClipDeviceName(name: string): string {
  const t: string = name.trim();
  const error: string = DeviceName.deviceNameError(t);
  if (error.length > 0) {
    return error;
  }
  SettingsStore.saveClipDeviceName(t);
  if (activeCtx !== null && (sharingEnabled() || transferEnabled())) {
    stopNow();
    start(activeCtx);
  }
  return '';
}

/** InputMethodService inputStart：记住上下文，任一功能打开就启动。 */
export function onInputStart(ctx: common.Context | null): void {
  activeCtx = ctx;
  if (ctx !== null && (sharingEnabled() || transferEnabled())) {
    start(ctx);
  }
}

/** inputStop：延迟停止，不阻塞键盘收起。 */
export function onInputStop(): void { stop(); }

/** 输入会话开始且开关打开时调用；重复调用幂等。 */
export function start(ctx: common.Context): void {
  if (stopTimer !== -1) { // 刚停到一半：取消延迟停止，保持原句柄
    clearTimeout(stopTimer);
    stopTimer = -1;
  }
  if (started || handle !== 0) {
    return;
  }
  const config: ClipConfig = {
    data_dir: `${ctx.filesDir}/clip`,
    tcp_port: 0,
    discovery_port: DISCOVERY_PORT,
    device_name: DeviceName.deviceName(),
  };
  const created: number = opiime.clipCreate(JSON.stringify(config));
  if (created === 0) {
    lastError = lastErrorText();
    return;
  }
  handle = created;
  started = true;
  if (!opiime.clipStart(handle)) {
    lastError = lastErrorText();
    stopNow();
    return;
  }
  lastError = '';
  readLimited = false;
  idlePolls = 0;
  applySavedTextRoutes();
  const createdAdapter: ClipboardAdapter = new ClipboardAdapter(
    (text: string): void => {
      // 自动剪贴板只属于「跨设备剪贴板」开关；只开传输时不得把本机复制内容广播出去。
      if (sharingEnabled()) {
        publishText(text);
      }
    },
    (): void => {
      readLimited = true;
    },
  );
  adapter = createdAdapter;
  createdAdapter.start();
  pollTimer = setInterval((): void => {
    pollOnce();
  }, POLL_MS);
  refreshStatus();
  refreshPeers();
}

/** picker/文件管理器可能让输入会话暂时结束；回到面板时内核若已停，用原上下文重启。 */
export function ensureStarted(): boolean {
  if (handle !== 0) {
    return true;
  }
  if (activeCtx !== null && (sharingEnabled() || transferEnabled())) {
    start(activeCtx);
  }
  return handle !== 0;
}

/** 会话启动时推一次持久化的定向路由；onlySelected 且无选中设备时用占位 id 防广播。 */
function applySavedTextRoutes(): void {
  if (handle === 0) {
    return;
  }
  const s: SettingsStore.ImeSettings = SettingsStore.load();
  if (!s.clipOnlySelected) {
    return;
  }
  const target: string = s.clipSelectedPeer.length > 0
    ? s.clipSelectedPeer : '00000000000000000000000000000000';
  opiime.clipSetTextRoutes(handle, target, target);
}

/** 输入会话结束：延迟到当前回调之后停止（Rust stop 会 join 后台线程，最多约 3 秒）。 */
export function stop(): void {
  if ((!started && handle === 0) || stopTimer !== -1) {
    return;
  }
  stopTimer = setTimeout((): void => {
    stopTimer = -1;
    stopNow();
  }, 0);
}

/** 扩展销毁：同步停止并释放句柄。 */
export function shutdown(): void {
  activeCtx = null;
  stopNow();
}

// ---------------------------------------------------------------- 配对 / 信任

export function pairStart(instanceId: string): void {
  lastError = '';
  if (handle === 0) {
    return;
  }
  if (!opiime.clipPairStart(handle, instanceId)) {
    lastError = lastErrorText();
  }
  refreshPeers();
}

/** 用户在 SAS 上点「允许」：accept=true；任何自动接受路径都不存在。 */
export function pairConfirm(instanceId: string, accept: boolean): void {
  pairingPrompt = null;
  if (handle === 0) {
    return;
  }
  if (!opiime.clipPairConfirm(handle, instanceId, accept)) {
    lastError = lastErrorText();
  }
  refreshPeers();
}

export function forgetPeer(instanceId: string): void {
  if (handle === 0) {
    return;
  }
  if (!opiime.clipForgetPeer(handle, instanceId)) {
    lastError = lastErrorText();
  }
  refreshPeers();
}

// ---------------------------------------------------------------- 剪贴板桥

/** PasteButton 点击成功后调用：读当前剪贴板并发布。临时授权只对这次点击有效。 */
export function publishCurrentClipboard(): void {
  lastError = '';
  if (adapter === null || handle === 0) {
    lastError = 'Cross-device clipboard is not running';
    return;
  }
  const text: string = adapter.readText();
  if (adapter.readBlocked()) {
    readLimited = true;
    lastError = 'Clipboard read permission not granted';
    return;
  }
  if (text.length === 0) {
    lastError = 'No plain text in the system clipboard';
    return;
  }
  if (utf8ByteLen(text) > MAX_TEXT_CHARS) {
    lastError = 'Clipboard content exceeds 256 KiB; not synced';
    return;
  }
  readLimited = false;
  publishText(text);
}

/** 传输面板的「剪贴板」入口：返回一句面板反馈（不记录内容）。 */
export function publishClipboardNow(): string {
  publishCurrentClipboard();
  return lastError.length > 0 ? lastError : 'Clipboard text sent (paired devices only)';
}

/** PasteButton 返回授权失败：不重试、不弹窗，只在设置页给提示。 */
export function markReadDenied(): void {
  readLimited = true;
  lastError = 'Clipboard read permission not granted';
}

function publishText(text: string): void {
  if (handle === 0 || text.length === 0 || utf8ByteLen(text) > MAX_TEXT_CHARS) {
    return;
  }
  const code: number = opiime.clipLocalText(handle, text);
  // 0=已发布 1=防回环抑制（正常，不上屏也不报错）-1=失败。
  if (code < 0) {
    lastError = lastErrorText();
  }
}

// ---------------------------------------------------------------- 内核事件

function pollOnce(): void {
  if (handle === 0) {
    return;
  }
  const json: string = opiime.clipPollEvent(handle, 0);
  if (json.length === 0) {
    idlePolls++;
    if (idlePolls >= REFRESH_EVERY_POLLS) {
      idlePolls = 0;
      refreshPeers();
      refreshStatus();
    }
    return;
  }
  idlePolls = 0;
  handleEvent(json);
  refreshPeers();
}

function handleEvent(json: string): void {
  if (eventSink !== null) {
    eventSink(json);
  }
  let event: RawEvent;
  try {
    event = JSON.parse(json) as RawEvent;
  } catch (e) {
    return;
  }
  const type: string = typeof event.type === 'string' ? event.type : '';
  if (type === 'peer_discovered' || type === 'peer_offline') {
    return;
  }
  if (type === 'pairing_prompt') {
    if (typeof event.instance_id === 'string' && typeof event.sas === 'string') {
      const parsed: ClipPairingPrompt = {
        instanceId: event.instance_id,
        name: typeof event.name === 'string' ? event.name : '',
        sas: event.sas,
        incoming: event.incoming === true,
      };
      pairingPrompt = parsed;
    }
    return;
  }
  if (type === 'pairing_finished') {
    const id: string = typeof event.instance_id === 'string' ? event.instance_id : '';
    if (pairingPrompt !== null && pairingPrompt.instanceId === id) {
      pairingPrompt = null;
    }
    const reason: string = typeof event.reason === 'string' ? event.reason : '';
    const name: string = peerName(id);
    lastPairing = event.trusted === true
      ? t('Paired with %s').replace('%s', name)
      : t('Pairing with %s incomplete%s').replace('%s', name)
        .replace('%s', reason.length > 0 ? t(': ') + reason : '');
    return;
  }
  if (type === 'clipboard_received') {
    if (!sharingEnabled()) {
      return;
    }
    const id: string = typeof event.instance_id === 'string' ? event.instance_id : '';
    const text: string = typeof event.text === 'string' ? event.text : '';
    lastSource = peerName(id);
    if (text.length > 0 && utf8ByteLen(text) <= MAX_TEXT_CHARS && adapter !== null) {
      if (!adapter.applyRemote(text)) {
        lastError = 'Failed to write to the system clipboard';
      }
    }
    return;
  }
  if (type === 'send_failed') {
    lastError = 'Failed to send to a paired device';
    return;
  }
  if (type === 'error') {
    lastError = typeof event.message === 'string' && event.message.length > 0
      ? event.message : 'Clipboard core error';
  }
}

// ---------------------------------------------------------------- 状态刷新

function refreshPeers(): void {
  if (handle === 0) {
    peers = [];
    return;
  }
  const json: string = opiime.clipPeers(handle);
  if (json.length === 0) {
    return;
  }
  const parsed: ClipPeer[] | null = parsePeerJson(json);
  if (parsed !== null) {
    peers = parsed;
  }
}

function refreshStatus(): void {
  if (handle === 0) {
    status = null;
    return;
  }
  const json: string = opiime.clipStatus(handle);
  if (json.length === 0) {
    return;
  }
  const parsed: ClipStatus | null = parseStatusJson(json);
  if (parsed !== null) {
    status = parsed;
  }
}

function peerName(instanceId: string): string {
  for (let i = 0; i < peers.length; i++) {
    if (peers[i].instanceId === instanceId) {
      return peers[i].name.length > 0 ? peers[i].name : instanceId.substring(0, 8);
    }
  }
  return instanceId.substring(0, 8);
}

// ---------------------------------------------------------------- 停止 / 工具

function stopNow(): void {
  if (stopTimer !== -1) {
    clearTimeout(stopTimer);
    stopTimer = -1;
  }
  // 先告诉传输层：内核要停了，未完成传输标记中断并清掉 staging。
  if (eventSink !== null) {
    eventSink('');
  }
  if (pollTimer !== -1) {
    clearInterval(pollTimer);
    pollTimer = -1;
  }
  if (adapter !== null) {
    adapter.stop();
    adapter = null;
  }
  if (handle !== 0) {
    opiime.clipStop(handle);
    opiime.clipDestroy(handle);
    handle = 0;
  }
  started = false;
  idlePolls = 0;
  peers = [];
  status = null;
  pairingPrompt = null;
  lastSource = '';
  lastError = '';
  lastPairing = '';
  readLimited = false;
}

function lastErrorText(): string {
  const message: string = opiime.clipLastError();
  return message.length > 0 ? message : 'Clipboard engine error';
}
