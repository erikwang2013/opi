// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 键盘内设置页（2026-10-22，工具条「关于」前的齿轮）：对齐 Android SettingsScreen
// 的**可用子集** —— 只放本端真有出口的开关，没有模糊音/纠错/简拼/词库导入导出这些
// 尚未桥接的项（不做假开关）。
//
// 皮肤 / 关于仍是独立面板：从本页进去时返回箭头回本页（KeyboardModes.openSubPanel），
// 从工具条直接进则返回键面。

import { AsrSection } from './AsrSection';
import * as ClipSync from './ClipSync';
import { ClipSection } from './ClipSection';
import * as SettingsStore from './SettingsStore';
import { LanguageRow, ensureLanguage, t } from './I18n';
import { KeyboardController } from './KeyboardController';
import { INPUT_MODES } from './InputModes';
import {
  ONE_HAND_LEFT, ONE_HAND_OFF, ONE_HAND_RIGHT, PanelView, openSubPanel, toggleAssociation
} from './KeyboardModes';
import { OpiMode } from './OpiEngine';
import { Palette, SKINS, paletteFor, scenePanelBg, sceneKeyBg } from './Palette';
import { sceneLabel } from './SceneTheme';
import { ModeChip, PanelHeader, appVersion } from './Panels';
import * as TransferSync from './TransferSync';
import { UpdateSection } from './UpdateCheck';

@Component
export struct SettingsPanel {
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiScene') scene: string = '';
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  @StorageLink('opiMode') mode: number = OpiMode.Pinyin as number;
  @StorageLink('opiLayout') layout: number = 0;
  @StorageLink('opiLearner') learner: number = 1;
  @StorageLink('opiPro') pro: number = 0;
  @StorageLink('opiShowOwn') showOwn: number = 0;
  @StorageLink('opiAssociationOn') association: number = 0;
  @StorageLink('opiOneHand') oneHand: number = 0;
  @StorageLink('opiFloat') floating: number = 0;
  @StorageLink('opiGame') game: number = 0;
  /** 跨设备传输开关（默认关闭；开后才显示工具条图标）。 */
  @StorageLink('opiTransfer') transfer: number = 0;
  /** 订阅语言键：切换后本页 t(...) 的文案当帧重渲染。 */
  @StorageLink('opiLang') lang: number = 0;
  /** 「清除用户词库」的两步确认（点了行才展开，避免误触清空学习成果）。 */
  @State clearConfirm: boolean = false;
  @State clipNameDraft: string = '';
  @State clipNameNote: string = '';
  @State saveDirDraft: string = '';
  @State saveDirNote: string = '';
  @State autoAccept: boolean = false;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  aboutToAppear(): void {
    ensureLanguage();
    this.clipNameDraft = SettingsStore.load().clipDeviceName;
    this.saveDirDraft = SettingsStore.load().transferSaveSubdir;
    this.autoAccept = SettingsStore.load().transferAutoAccept;
  }

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  private openSub(v: PanelView): void {
    openSubPanel(v);
    this.ctrl.publish();
  }

  @Builder
  Section(title: string) {
    Text(title)
      .fontSize(this.elder === 1 ? 13 : 11).fontWeight(FontWeight.Bold)
      .fontColor(this.pal().dimFg).width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 4 })
  }

  @Builder
  SwitchRow(label: string, desc: string, checked: boolean, action: () => void) {
    Row() {
      Column() {
        Text(label)
          .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
        if (desc.length > 0) {
          Text(desc)
            .fontSize(this.elder === 1 ? 12 : 11).fontColor(this.pal().dimFg)
            .margin({ top: 2 }).maxLines(2)
        }
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: checked })
        .selectedColor(this.pal().accent)
        .onChange((isOn: boolean) => {
          if (isOn !== checked) {
            action();
          }
        })
    }
    .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
  }

  @Builder
  ActionRow(label: string, desc: string, value: string, action: () => void) {
    Row() {
      Column() {
        Text(label)
          .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
        if (desc.length > 0) {
          Text(desc)
            .fontSize(this.elder === 1 ? 12 : 11).fontColor(this.pal().dimFg)
            .margin({ top: 2 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(value)
        .fontSize(this.elder === 1 ? 14 : 12).fontColor(this.pal().dimFg)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 8 })
      Text('›').fontSize(18).fontColor(this.pal().dimFg).margin({ left: 6 })
    }
    .width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .onClick(action)
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
      Text(value)
        .fontSize(this.elder === 1 ? 14 : 12).fontColor(this.pal().dimFg)
        .layoutWeight(1).textAlign(TextAlign.End).margin({ left: 8 })
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
  }

  build() {
    Column() {
      PanelHeader({
        title: t('Settings'), hint: t('Common / Keys / Appearance / About'),
        onClose: () => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        Column() {
          LanguageRow()
          this.Section(t('Common'))
          this.SwitchRow(t('Learning'), t('Learn word frequencies from your choices'), this.learner === 1, () => {
            this.ctrl.toggleLearner();
          })
          this.SwitchRow(t('Smart association'), t('Suggest common continuations after commit (off by default)'), this.association === 1, () => {
            toggleAssociation();
            this.ctrl.publish();
          })
          this.SwitchRow(t('English Pro mode'), t('English candidates and suggestions; when off, letters are committed directly'), this.pro === 1, () => {
            this.ctrl.toggleEnglishPro();
          })
          this.SwitchRow(t('Show own stickers in emoji'), t('Show Opi sticker category in the emoji page'), this.showOwn === 1, () => {
            this.ctrl.toggleShowOwn();
          })
          this.InfoRow(t('Dictionaries'), t(this.ctrl.dictionaryDegraded() ? 'Built-in fallback dictionary (full dictionary not installed)' : 'Full dictionary'))
          this.ActionRow(t('Clear user words'), t('Delete learned word frequencies; built-in dictionaries are unaffected'), '', () => {
            this.clearConfirm = true;
          })
          if (this.clearConfirm) {
            Row() {
              Text(t('Clear all user words?'))
                .fontSize(this.elder === 1 ? 14 : 12).fontColor(this.pal().panelFg).layoutWeight(1)
              Button(t('Cancel'))
                .fontSize(13).height(30).backgroundColor(sceneKeyBg(this.pal().keyBg))
                .fontColor(this.pal().keyFg).margin({ right: 8 })
                .onClick(() => {
                  this.clearConfirm = false;
                })
              Button(t('Clear'))
                .fontSize(13).height(30).backgroundColor(this.pal().accent)
                .fontColor(this.pal().highlightFg)
                .onClick(() => {
                  this.ctrl.clearUserWords();
                  this.clearConfirm = false;
                })
            }
            .width('100%').padding({ left: 14, right: 14, top: 2, bottom: 8 })
          }

          this.Section(t('Voice input'))
          AsrSection()

          this.Section(t('Cross-device clipboard'))
          ClipSection()

          this.Section(t('Cross-device transfer'))
          this.SwitchRow(t('Cross-device transfer'), t('Discover nearby paired devices to send files/folders/media/text/clipboard; off by default'),
            this.transfer === 1, () => {
              TransferSync.setEnabled(this.transfer !== 1);
              this.ctrl.publish();
            })
          this.SwitchRow(t('Receive transfers by default'),
            t('Automatically accept transfers from paired devices and save to the receive folder'),
            this.autoAccept, () => {
              this.autoAccept = !this.autoAccept;
              SettingsStore.saveTransferAutoAccept(this.autoAccept);
            })
          Row() {
            TextInput({ text: this.clipNameDraft, placeholder: t('Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name') })
              .layoutWeight(1)
              .fontSize(this.elder === 1 ? 15 : 13)
              .onChange((value: string) => {
                this.clipNameDraft = value;
                this.clipNameNote = '';
              })
            Button(t('Save name'))
              .fontSize(this.elder === 1 ? 14 : 12)
              .margin({ left: 8 })
              .onClick(() => {
                const error: string = ClipSync.setClipDeviceName(this.clipNameDraft);
                this.clipNameNote = error.length > 0 ? error : t('Device name saved');
              })
          }
          .width('100%').padding({ left: 14, right: 14, top: 4, bottom: 4 })
          if (this.clipNameNote.length > 0) {
            Text(this.clipNameNote)
              .fontSize(this.elder === 1 ? 13 : 11).fontColor(this.pal().dimFg)
              .width('100%').padding({ left: 14, right: 14, bottom: 6 })
          }
          Row() {
            TextInput({ text: this.saveDirDraft, placeholder: t('Receive subfolder, leave empty for Download/opi') })
              .layoutWeight(1)
              .fontSize(this.elder === 1 ? 15 : 13)
              .onChange((value: string) => {
                this.saveDirDraft = value;
                this.saveDirNote = '';
              })
            Button(t('Save folder'))
              .fontSize(this.elder === 1 ? 14 : 12)
              .margin({ left: 8 })
              .onClick(() => {
                const error: string = TransferSync.saveSubdirError(this.saveDirDraft);
                if (error.length > 0) {
                  this.saveDirNote = error;
                } else {
                  SettingsStore.saveTransferSaveSubdir(this.saveDirDraft.trim());
                  this.saveDirNote = t('Receive folder saved');
                }
              })
          }
          .width('100%').padding({ left: 14, right: 14, top: 4, bottom: 4 })
          if (this.saveDirNote.length > 0) {
            Text(this.saveDirNote)
              .fontSize(this.elder === 1 ? 13 : 11).fontColor(this.pal().dimFg)
              .width('100%').padding({ left: 14, right: 14, bottom: 6 })
          }

          this.Section(t('Keyboard'))
          this.ActionRow(t('Input mode'), t('Keyboard layout and input scheme'), t(INPUT_MODES[this.layout].label), () => {
            this.openSub(PanelView.InputMode);
          })
          this.SwitchRow(t('Traditional mode'), t('Use Traditional Chinese dictionary for Chinese input'), this.mode === (OpiMode.Traditional as number), () => {
            this.ctrl.toggleTraditional();
          })
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ModeChip({
              label: t('One-handed mode: off'), selected: this.oneHand === ONE_HAND_OFF,
              onTap: () => {
                this.ctrl.setOneHand(ONE_HAND_OFF);
              }
            })
            ModeChip({
              label: t('One-handed mode: left'), selected: this.oneHand === ONE_HAND_LEFT,
              onTap: () => {
                this.ctrl.setOneHand(ONE_HAND_LEFT);
              }
            })
            ModeChip({
              label: t('One-handed mode: right'), selected: this.oneHand === ONE_HAND_RIGHT,
              onTap: () => {
                this.ctrl.setOneHand(ONE_HAND_RIGHT);
              }
            })
          }.width('100%').padding({ left: 10, right: 10, top: 2 })
          this.SwitchRow(t('Floating mode'), t('Narrow and center the keyboard; draggable'), this.floating === 1, () => {
            this.ctrl.toggleFloating();
          })
          this.SwitchRow(t('Gaming mode'), t('Shorter keyboard to reduce obstruction'), this.game === 1, () => {
            this.ctrl.toggleGame();
          })

          this.Section(t('Appearance'))
          this.ActionRow(t('Skin'), t('11 solid + 19 dynamic; tap to apply'),
            t(this.scene.length > 0 ? sceneLabel(this.scene) : SKINS[this.skin].label), () => {
            this.openSub(PanelView.Skin);
          })
          this.SwitchRow(t('Dark mode'), t('Dark keyboard palette'), this.dark === 1, () => {
            this.ctrl.toggleDark();
          })
          this.SwitchRow(t('Elder mode'), t('Large-key keyboard and panels'), this.elder === 1, () => {
            this.ctrl.toggleElder();
          })

          this.Section(t('About'))
          this.InfoRow(t('Version'), `v${appVersion()}`)
          Column() {
            UpdateSection({ currentVersion: appVersion() })
          }.width('100%').padding({ left: 14, right: 14, top: 2, bottom: 4 })
          this.ActionRow(t('About and links'), t('Overview / copyright / project links'), '', () => {
            this.openSub(PanelView.About);
          })
        }
        .width('100%').padding({ bottom: 10 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(scenePanelBg(this.pal().panelBg))
  }
}
