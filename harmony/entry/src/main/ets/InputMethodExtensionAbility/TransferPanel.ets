// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 键盘内「跨设备传输」面板（工具条传输图标进入，设置开关开启才显示）。
// 设备发现/信任/配对沿用 ClipSync（同一个 opi-clip 节点）；本页只做选择、发送、
// 接收答复与进度投影。文件路径只来自系统 picker，入站只落应用沙箱，不需要新权限。
// 布局跟随设置页：PanelHeader + Scroll，颜色全部取当前皮肤。

import { BusinessError } from '@kit.BasicServicesKit';
import * as ClipSync from './ClipSync';
import * as TransferSync from './TransferSync';
import * as SettingsStore from './SettingsStore';
import { t } from './I18n';
import { KeyboardController } from './KeyboardController';
import { Palette, paletteFor, sceneKeyBg } from './Palette';
import { PanelHeader } from './Panels';
import { ClipPeer } from './ClipTypes';
import { ClipTransfer, TransferPhase, formatTransferBytes } from './TransferProtocol';
import { TransferKind } from './TransferFiles';

@Component
export struct TransferPanel {
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  /** 订阅语言键：面板打开时切换语言也能当帧重渲染。 */
  @StorageLink('opiLang') lang: number = 0;
  @State peers: ClipPeer[] = [];
  @State transfers: ClipTransfer[] = [];
  @StorageLink('opiClipSelectedPeer') selectedId: string = '';
  @StorageLink('opiClipOnlySelected') onlySelected: boolean = false;
  @State running: boolean = false;
  @State message: string = '';
  @State textOpen: boolean = false;
  @State draft: string = '';
  @State busy: boolean = false;
  @State openNote: string = '';
  private timer: number = -1;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  aboutToAppear(): void {
    const saved: SettingsStore.ImeSettings = SettingsStore.load();
    if (saved.clipSelectedPeer.length > 0) { this.selectedId = saved.clipSelectedPeer; }
    this.onlySelected = saved.clipOnlySelected;
    this.refresh();
    this.applyRoutes();
    this.timer = setInterval((): void => {
      this.refresh();
    }, 500);
  }

  private applyRoutes(): void {
    if (this.onlySelected && this.selectedId.length === 0) {
      return; // 不把「只发选中设备」退化成空串（空串 = 全部已配对设备）
    }
    TransferSync.setTextRoutes(this.onlySelected ? this.selectedId : '');
  }

  aboutToDisappear(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  private fs(normal: number): number {
    return this.elder === 1 ? normal + 2 : normal;
  }

  private refresh(): void {
    const wasRunning: boolean = this.running;
    this.running = ClipSync.isRunning();
    if (this.onlySelected && !wasRunning && this.running) {
      this.applyRoutes();
    }
    const peers: ClipPeer[] = ClipSync.peerList().slice();
    const previousSelection: string = this.selectedId;
    this.peers = peers;
    this.transfers = TransferSync.list().slice();
    this.message = TransferSync.feedback();
    let stillThere: boolean = false;
    for (let i = 0; i < peers.length; i++) {
      const peer: ClipPeer = peers[i];
      if (peer.instanceId === this.selectedId && peer.trusted && peer.connected) {
        stillThere = true;
        break;
      }
    }
    if (!stillThere && !this.onlySelected) {
      this.selectedId = '';
      for (let i = 0; i < peers.length; i++) {
        if (peers[i].trusted && peers[i].connected) {
          this.selectedId = peers[i].instanceId;
          break;
        }
      }
    }
    if (this.onlySelected && this.selectedId !== previousSelection) {
      this.applyRoutes();
    }
  }

  private selectedName(): string {
    for (let i = 0; i < this.peers.length; i++) {
      if (this.peers[i].instanceId === this.selectedId) {
        return this.peers[i].name.length > 0
          ? this.peers[i].name : this.peers[i].instanceId.substring(0, 8);
      }
    }
    return '';
  }

  private canSend(): boolean {
    return this.selectedId.length > 0 && this.running && !this.busy;
  }

  private pick(kind: TransferKind): void {
    if (!this.canSend()) {
      return;
    }
    this.busy = true;
    this.openNote = '';
    TransferSync.sendPicked(kind, this.selectedId)
      .then((): void => {
        this.busy = false;
        this.refresh();
      })
      .catch((): void => {
        this.busy = false;
        this.message = 'Send failed';
      });
  }

  private sendText(): void {
    if (!this.canSend()) {
      return;
    }
    TransferSync.sendText(this.draft);
    this.draft = '';
    this.textOpen = false;
    this.refresh();
  }

  private titleFor(item: ClipTransfer): string {
    const first: string = item.files.length > 0 ? item.files[0].relativePath : '';
    if (first.length === 0) {
      return item.outgoing ? t('Send to') + ' ' + item.peerName : t('From') + ' ' + item.peerName;
    }
    return item.files.length > 1
      ? `${first} ${t('...')} ${item.files.length} ${t('items')}`
      : first;
  }

  private percentOf(item: ClipTransfer): number {
    if (item.totalBytes <= 0) {
      return 0;
    }
    return Math.max(0, Math.min(100,
      Math.floor(item.transferredBytes * 100 / item.totalBytes)));
  }

  @Builder
  Section(title: string) {
    Text(title)
      .fontSize(this.fs(11)).fontWeight(FontWeight.Bold).fontColor(this.pal().dimFg)
      .width('100%').padding({ left: 14, right: 14, top: 10, bottom: 4 })
  }

  @Builder
  Hint(text: string) {
    Text(text)
      .fontSize(this.fs(10)).fontColor(this.pal().dimFg)
      .width('100%').padding({ left: 14, right: 14, top: 2, bottom: 6 })
  }

  @Builder
  MiniButton(label: string, primary: boolean, action: () => void) {
    Button(label)
      .fontSize(this.fs(12)).height(30)
      .backgroundColor(primary ? this.pal().accent : sceneKeyBg(this.pal().keyBg))
      .fontColor(primary ? this.pal().highlightFg : this.pal().keyFg)
      .margin({ left: 6 })
      .onClick(action)
  }

  @Builder
  SendRow(label: string, desc: string, action: () => void) {
    Row() {
      Column() {
        Text(label).fontSize(this.fs(14))
          .fontColor(this.canSend() ? this.pal().panelFg : this.pal().dimFg)
        Text(desc).fontSize(this.fs(10)).fontColor(this.pal().dimFg)
          .margin({ top: 2 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(this.canSend() ? t('Send') + ' ›' : t('Select a device first'))
        .fontSize(this.fs(12)).fontColor(this.canSend() ? this.pal().accent : this.pal().dimFg)
    }
    .width('100%').padding({ left: 14, right: 14, top: 9, bottom: 9 })
    .onClick((): void => {
      if (this.canSend()) {
        action();
      }
    })
  }

  /** 系统限制后台读剪贴板：借 PasteButton 的一次性临时授权读当前内容。 */
  @Builder
  ClipboardRow() {
    Row() {
      Column() {
        Text(t('Clipboard')).fontSize(this.fs(14)).fontColor(this.pal().panelFg)
        Text(t('Read the current system clipboard and send it; content is not shown or logged'))
          .fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ top: 2 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      PasteButton({ icon: PasteIconStyle.LINES, text: PasteDescription.PASTE })
        .fontSize(this.fs(12)).height(32)
        .onClick((event: ClickEvent, result: PasteButtonOnClickResult, error?: BusinessError<void>): void => {
          if (result === PasteButtonOnClickResult.SUCCESS) {
            TransferSync.sendClipboard();
          } else {
            ClipSync.markReadDenied();
            this.message = ClipSync.errorText();
          }
          this.refresh();
        })
    }
    .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
  }

  @Builder
  PeerRow(peer: ClipPeer) {
    Row() {
      Column() {
        Text(peer.name.length > 0 ? peer.name : peer.instanceId.substring(0, 8))
          .fontSize(this.fs(14)).fontColor(this.pal().panelFg)
        Text(peer.trusted
          ? (peer.connected ? t('Connected · Paired') : t('Disconnected · Paired'))
          : t('Not paired'))
          .fontSize(this.fs(10))
          .fontColor(peer.trusted && peer.connected ? this.pal().accent : this.pal().dimFg)
          .margin({ top: 2 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (peer.trusted && peer.connected) {
        Text(this.selectedId === peer.instanceId ? t('Selected') : t('Select'))
          .fontSize(this.fs(12))
          .fontColor(this.selectedId === peer.instanceId ? this.pal().accent : this.pal().dimFg)
      }
    }
    .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
    .backgroundColor(this.selectedId === peer.instanceId
      ? sceneKeyBg(this.pal().keyBg) : '#00000000')
    .onClick((): void => {
      if (peer.trusted && peer.connected) {
        this.selectedId = peer.instanceId;
        SettingsStore.saveClipSelectedPeer(peer.instanceId);
        this.openNote = '';
        this.applyRoutes();
      }
    })
  }

  @Builder
  TransferCard(item: ClipTransfer) {
    Column() {
      Row() {
        Text(this.titleFor(item))
          .fontSize(this.fs(13)).fontColor(this.pal().panelFg)
          .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(item.outgoing ? t('Send') : t('Receive'))
          .fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ left: 8 })
      }
      .width('100%')
      if (item.phase === TransferPhase.Offered) {
        Text(`${item.files.length} ${t('items')} · ${formatTransferBytes(item.totalBytes)}`)
          .fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ top: 3 })
        Row() {
          this.MiniButton(t('Reject'), false, (): void => {
            TransferSync.respond(item.id, false);
            this.refresh();
          })
          this.MiniButton(t('Receive'), true, (): void => {
            TransferSync.respond(item.id, true);
            this.refresh();
          })
        }.margin({ top: 6 })
      } else if (item.phase === TransferPhase.Active) {
        Text(TransferSync.progressText(item))
          .fontSize(this.fs(11)).fontColor(this.pal().accent).margin({ top: 3 })
        Row() {
          this.MiniButton(t('Cancel'), false, (): void => {
            TransferSync.cancel(item.id);
            this.refresh();
          })
        }.margin({ top: 4 })
      } else if (item.phase === TransferPhase.Completed) {
        Text(`${t('Done')} · ${formatTransferBytes(item.totalBytes)}`)
          .fontSize(this.fs(10)).fontColor(this.pal().accent).margin({ top: 3 })
        if (!item.outgoing && item.savedDir.length > 0) {
          Row() {
            this.MiniButton(t('Open folder'), false, (): void => {
              this.openNote = TransferSync.openFolder(item.savedDir);
            })
          }.margin({ top: 4 })
        }
      } else if (item.phase === TransferPhase.Failed) {
        Text(`${t('Failed')}${item.reason.length > 0 ? t(': ') + t(item.reason) : ''}`)
          .fontSize(this.fs(10)).fontColor('#C62828').margin({ top: 3 })
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      } else {
        Text(t('Canceled')).fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ top: 3 })
      }
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
    .border({ width: { bottom: 1 }, color: sceneKeyBg(this.pal().keyBg) })
  }

  build() {
    Column() {
      PanelHeader({
        title: t('Cross-device transfer'),
        hint: t('Nearby devices · Files / folders / media / text / clipboard'),
        onClose: (): void => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        Column() {
          Row() {
            Text(this.running ? t('Discovery and transfer running') : t('Waiting for keyboard input session'))
              .fontSize(this.fs(11))
              .fontColor(this.running ? this.pal().accent : this.pal().dimFg)
              .layoutWeight(1)
            if (!this.running) {
              this.MiniButton(t('Retry'), true, (): void => {
                if (!ClipSync.ensureStarted()) {
                  this.message = t('Transfer engine is not running; reopen the keyboard');
                }
                this.refresh();
              })
            }
          }
          .width('100%').padding({ left: 14, right: 14, top: 6, bottom: 2 })

          this.Section(t('Nearby devices'))
          if (this.peers.length === 0) {
            this.Hint(t('No devices found. Make sure both devices are on the same LAN, both have transfer enabled, and this device is not limited by Basic experience mode.'))
          }
          ForEach(this.peers, (peer: ClipPeer): void => {
            this.PeerRow(peer)
          }, (peer: ClipPeer): string => peer.instanceId)
          if (this.selectedId.length > 0) {
            this.Hint(t('Current target') + t(': ') + this.selectedName())
          }
          if (TransferSync.hasTrustedPeer() && this.selectedId.length === 0) {
            this.Hint(t('The paired device is offline; send again after it comes online.'))
          }
          if (!TransferSync.hasTrustedPeer()) {
            this.Hint(t('No paired devices yet: go to Settings → Cross-device clipboard and confirm the 6-digit code with the other device.'))
          }

          if (this.peers.length > 0) {
            Row() {
              Column() {
                Text(t('Send/receive text/clipboard with selected device only'))
                  .fontSize(this.fs(13)).fontColor(this.pal().panelFg)
                Text(t('When off, send to and receive from all paired devices'))
                  .fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Toggle({ type: ToggleType.Switch, isOn: this.onlySelected })
                .onChange((on: boolean): void => {
                  if (on && this.selectedId.length === 0) {
                    this.message = t('Select a device first, then enable directed send/receive');
                    return;
                  }
                  this.onlySelected = on;
                  SettingsStore.saveClipOnlySelected(on);
                  this.applyRoutes();
                })
            }
            .width('100%').padding({ left: 14, right: 14, top: 6, bottom: 6 })
          }

          this.Section(t('Send'))
          this.SendRow(t('Photos / videos'), t('Pick from the system gallery, up to 128'),
            (): void => {
              this.pick(TransferKind.Media);
            })
          this.SendRow(t('File'), t('Pick from the system file picker, up to 128'),
            (): void => {
              this.pick(TransferKind.Files);
            })
          this.SendRow(t('Folder'), t('Select a whole folder; the engine sends it recursively'),
            (): void => {
              this.pick(TransferKind.Folder);
            })
          Row() {
            Column() {
              Text(t('Text')).fontSize(this.fs(14))
                .fontColor(this.canSend() ? this.pal().panelFg : this.pal().dimFg)
              Text(t('Up to 256 KiB, sent only to paired devices'))
                .fontSize(this.fs(10)).fontColor(this.pal().dimFg).margin({ top: 2 })
            }
            .layoutWeight(1).alignItems(HorizontalAlign.Start)
            Text(this.textOpen ? t('Collapse') : t('Input') + ' ›')
              .fontSize(this.fs(12))
              .fontColor(this.canSend() ? this.pal().accent : this.pal().dimFg)
          }
          .width('100%').padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .onClick((): void => {
            if (this.canSend()) {
              this.textOpen = !this.textOpen;
            }
          })
          if (this.textOpen) {
            Column() {
              TextArea({
                text: this.draft,
                placeholder: t('Enter the text to send'),
              })
                .fontSize(this.fs(14)).height(72).width('100%')
                .backgroundColor(sceneKeyBg(this.pal().keyBg))
                .fontColor(this.pal().keyFg)
                .onChange((value: string): void => {
                  this.draft = value;
                })
              Row() {
                this.MiniButton(t('Cancel'), false, (): void => {
                  this.textOpen = false;
                  this.draft = '';
                })
                this.MiniButton(t('Send text'), true, (): void => {
                  this.sendText();
                })
              }.width('100%').justifyContent(FlexAlign.End).margin({ top: 6 })
            }
            .width('100%').padding({ left: 14, right: 14, top: 2, bottom: 8 })
          }
          this.ClipboardRow()

          if (this.message.length > 0) {
            Text(t(this.message))
              .fontSize(this.fs(11)).fontColor(this.pal().accent)
              .width('100%').padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .maxLines(3)
          }

          this.Section(t('Transfer history'))
          if (this.transfers.length === 0) {
            this.Hint(t('No transfers yet. Incoming requests will wait here for confirmation.'))
          }
          ForEach(this.transfers, (item: ClipTransfer): void => {
            this.TransferCard(item)
          }, (item: ClipTransfer): string => `${item.id}-${item.phase}-${item.transferredBytes}`)
          if (this.transfers.length > 0 && TransferSync.hasFinished()) {
            Row() {
              this.MiniButton(t('Clear finished'), false, (): void => {
                TransferSync.clearFinished();
                this.openNote = '';
                this.refresh();
              })
            }
            .width('100%').justifyContent(FlexAlign.End).padding({ left: 14, right: 14, top: 4 })
          }

          if (this.openNote.length > 0) {
            Text(this.openNote)
              .fontSize(this.fs(10)).fontColor(this.pal().dimFg)
              .width('100%').padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          this.Hint(t('Received files are saved under the app sandbox Download/opi. HarmonyOS does not grant public Downloads write access to normal input-method extensions; uninstalling removes this folder, so move important files out in time.'))
          this.Hint(t('Cross-device transfer runs only while the keyboard input session is active; hiding the keyboard interrupts unfinished transfers.'))
        }
        .width('100%').padding({ bottom: 10 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(this.pal().panelBg)
  }
}
