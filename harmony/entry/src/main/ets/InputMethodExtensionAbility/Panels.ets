// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 工具条面板：皮肤 / 键盘模式 / 关于 / 输入模式（Android ImeToolbar.kt 的四个面板）。
// 符号页与生僻字面板在 SymbolPage.ets（数据驱动、体量更大）。
//
// 形态与 Android 同一套：左上「‹ 返回」+ 标题 + 提示，整片盖住键面；皮肤**不自动关**
// （要连换着比），键盘模式可连开多个，输入模式选中即换（控制器决定收起或转生僻字）。

import { bundleManager } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { KeyboardController } from './KeyboardController';
import { OpiMode } from './OpiEngine';
import { INPUT_MODES, InputMode, currentModeIndex } from './InputModes';
import { ONE_HAND_LEFT, ONE_HAND_OFF, ONE_HAND_RIGHT, darkEnabled, elderEnabled } from './KeyboardModes';
import { Palette, SKINS, Skin, paletteFor, scenePanelBg, sceneKeyBg } from './Palette';
import { SCENES, SceneSkin } from './SceneTheme';
import { UpdateSection } from './UpdateCheck';
import { ensureLanguage, t } from './I18n';
import { CreditSection, OPEN_SOURCE_CREDITS } from './Credits';

const ABOUT_INTRO: string =
  'opi (Open People Input) is a back-to-basics, multi-platform input method for everyone.' +
  'Open People Input is open, simple and cross-platform,' +
  'dedicated to an input experience free from interruption, surveillance and lock-in.';
const ABOUT_HOME_URL: string = 'https://opi.erik.xyz';
const ABOUT_PROJECT_URL: string = 'https://github.com/erikwang2013/opi';
const ABOUT_BLOG_URL: string = 'https://erik.xyz';
const ABOUT_PRIVACY_URL: string = 'https://opi.erik.xyz/privacy/index.html';

// ---------------------------------------------------------------- 零件

/** 面板头（四个面板 + 符号页共用）：返回 / 标题 / 提示 / 收起。 */
@Component
export struct PanelHeader {
  @Prop title: string = '';
  @Prop hint: string = '';
  onClose: () => void = () => {
  };
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  build() {
    Column() {
      // 2026-10-21 用户裁决：返回箭头单独一行，标题/提示下一行（对齐 Android）。
      Row() {
        SymbolGlyph($r('sys.symbol.arrow_left'))
          .fontSize(20).fontColor([this.pal().toolbarFg]).accessibilityText(t('Back'))
          .padding({ left: 14, right: 10, top: 4, bottom: 4 })
          .onClick(this.onClose)
      }.width('100%').height(28)
      Row() {
        Text(t(this.title))
          .fontSize(15).fontColor(this.pal().panelFg).fontWeight(FontWeight.Bold)
        Text(t(this.hint))
          .fontSize(11).fontColor(this.pal().dimFg).layoutWeight(1)
          .padding({ left: 8 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.width('100%').height(24).padding({ left: 10 })
    }
    .width('100%').height(54)
  }
}

/** 面板选项 chip：选中 = 强调色描边 + 粗体 + 行尾 ✓。 */
@Component
export struct ModeChip {
  @Prop label: string = '';
  @Prop selected: boolean = false;
  onTap: () => void = () => {
  };
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;

  build() {
    Text(this.selected ? `${t(this.label)} ✓` : t(this.label))
      .fontSize(this.elder === 1 ? 17 : 14)
      .fontColor(this.selected ? paletteFor(this.skin, this.dark === 1, this.elder === 1).accent
        : paletteFor(this.skin, this.dark === 1, this.elder === 1).panelFg)
      .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Normal)
      .backgroundColor(sceneKeyBg(paletteFor(this.skin, this.dark === 1, this.elder === 1).keyBg))
      .border({
        width: this.selected ? 2 : 1,
        color: this.selected ? paletteFor(this.skin, this.dark === 1, this.elder === 1).accent
          : paletteFor(this.skin, this.dark === 1, this.elder === 1).dimFg
      })
      .borderRadius(8)
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .margin({ left: 4, right: 4, top: 4, bottom: 4 })
      .onClick(this.onTap)
  }
}

/** 一张皮肤卡：小键盘样张 + 名字。 */
@Component
struct SkinCard {
  @Prop index: number = 0;
  @Prop selected: boolean = false;
  onTap: () => void = () => {
  };

  build() {
    Column() {
      Column() {
        ForEach([0, 1, 2], (row: number) => {
          Row() {
            ForEach([0, 1, 2, 3], (col: number) => {
              Text('')
                .layoutWeight(1).height(5).borderRadius(1)
                .backgroundColor(row === 1 && col === 2
                  ? SKINS[this.index].palette.highlightBg : SKINS[this.index].palette.keyBg)
                .margin({ left: 1, right: 1 })
            }, (col: number) => `c-${col}`)
          }.width('100%').margin({ top: row === 0 ? 0 : 2 })
        }, (row: number) => `r-${row}`)
      }
      .width('86%').height(46).padding(6).borderRadius(6)
      .backgroundColor(SKINS[this.index].palette.barBg)
      .border({
        width: this.selected ? 2 : 1,
        color: this.selected ? SKINS[this.index].palette.accent : SKINS[this.index].palette.dimFg
      })
      Text(t(SKINS[this.index].label))
        .fontSize(11).margin({ top: 3 }).maxLines(1)
        .fontColor(this.selected ? SKINS[this.index].palette.accent : SKINS[this.index].palette.panelFg)
        .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Normal)
    }
    .width(78).height(84).justifyContent(FlexAlign.Center)
    .margin({ left: 4, right: 4 })
    .onClick(this.onTap)
  }
}

/** 一张动态皮肤卡：直接显示该主题的高清插画缩略图。 */
@Component
struct SceneCard {
  @Prop index: number = 0;
  @Prop selected: boolean = false;
  onTap: () => void = () => {
  };

  build() {
    Column() {
      Image(SCENES[this.index].image)
        .width('90%').height(35).objectFit(ImageFit.Cover).borderRadius(6)
        .border({
          width: this.selected ? 2 : 1,
          color: this.selected ? SKINS[SCENES[this.index].skin].palette.accent : '#33000000'
        })
      Text(t(SCENES[this.index].label))
        .fontSize(11).margin({ top: 3 }).maxLines(1)
        .fontColor(this.selected ? SKINS[SCENES[this.index].skin].palette.accent
          : SKINS[SCENES[this.index].skin].palette.panelFg)
        .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Normal)
    }
    .width(78).height(68).justifyContent(FlexAlign.Center)
    .margin({ left: 4, right: 4 })
    .onClick(this.onTap)
  }
}

// ---------------------------------------------------------------- 皮肤

@Component
export struct SkinPanel {
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiScene') scene: string = '';
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  build() {
    Column() {
      PanelHeader({
        title: 'Skin', hint: '11 solid + 19 dynamic; tap to apply',
        onClose: () => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        Column() {
          Text(t('Solid colour'))
            .fontSize(12).fontWeight(FontWeight.Bold).fontColor(this.pal().panelFg)
            .width('100%').padding({ left: 8, top: 8, bottom: 2 })
          // 11 款纯色（清爽排首；SKINS[0] 是旧「不改动」，不再列出）。
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach([5, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11], (idx: number, i: number) => {
              SkinCard({
                index: idx,
                selected: this.scene.length === 0 && idx === this.skin,
                onTap: () => {
                  this.ctrl.selectSkin(idx);
                }
              })
            }, (idx: number, i: number) => `skin-${idx}`)
          }.width('100%').padding({ left: 8, right: 8, top: 2 })
          Text(t('Dynamic'))
            .fontSize(12).fontWeight(FontWeight.Bold).fontColor(this.pal().panelFg)
            .width('100%').padding({ left: 8, top: 10, bottom: 2 })
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach(SCENES, (s: SceneSkin, i: number) => {
              SceneCard({
                index: i,
                selected: this.scene === s.id,
                onTap: () => {
                  this.ctrl.selectScene(s.skin, s.id);
                }
              })
            }, (s: SceneSkin) => `scene-${s.id}`)
          }.width('100%').padding({ left: 8, right: 8, top: 2, bottom: 8 })
        }.width('100%')
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(scenePanelBg(this.pal().panelBg))
  }
}

// ---------------------------------------------------------------- 键盘模式

@Component
export struct KeyboardModePanel {
  @StorageLink('opiMode') mode: number = OpiMode.Pinyin as number;
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  @StorageLink('opiOneHand') oneHand: number = 0;
  @StorageLink('opiFloat') floating: number = 0;
  @StorageLink('opiGame') game: number = 0;
  @StorageLink('opiShowOwn') showOwn: number = 0;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  build() {
    Column() {
      PanelHeader({
        title: 'Keyboard mode', hint: 'Multiple can be on; tap again to turn off',
        onClose: () => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        // Flex 折行（Android FlowRow + 可滚动）：窄屏/长辈字号不裁项。
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ModeChip({
            label: 'Traditional mode', selected: this.mode === (OpiMode.Traditional as number),
            onTap: () => {
              this.ctrl.toggleTraditional();
            }
          })
          ModeChip({
            label: 'One-handed mode: off', selected: this.oneHand === ONE_HAND_OFF,
            onTap: () => {
              this.ctrl.setOneHand(ONE_HAND_OFF);
            }
          })
          ModeChip({
            label: 'One-handed mode: left', selected: this.oneHand === ONE_HAND_LEFT,
            onTap: () => {
              this.ctrl.setOneHand(ONE_HAND_LEFT);
            }
          })
          ModeChip({
            label: 'One-handed mode: right', selected: this.oneHand === ONE_HAND_RIGHT,
            onTap: () => {
              this.ctrl.setOneHand(ONE_HAND_RIGHT);
            }
          })
          ModeChip({
            label: 'Floating mode', selected: this.floating === 1,
            onTap: () => {
              this.ctrl.toggleFloating();
            }
          })
          ModeChip({
            label: 'Gaming mode', selected: this.game === 1,
            onTap: () => {
              this.ctrl.toggleGame();
            }
          })
          ModeChip({
            label: 'Dark mode', selected: darkEnabled(),
            onTap: () => {
              this.ctrl.toggleDark();
            }
          })
          ModeChip({
            label: 'Elder mode', selected: elderEnabled(),
            onTap: () => {
              this.ctrl.toggleElder();
            }
          })
          ModeChip({
            label: 'Show own stickers in emoji', selected: this.showOwn === 1,
            onTap: () => {
              this.ctrl.toggleShowOwn();
            }
          })
        }.width('100%').padding({ left: 8, right: 8, top: 4, bottom: 8 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(scenePanelBg(this.pal().panelBg))
  }
}

// ---------------------------------------------------------------- 关于

let cachedVersion: string = '';

export function appVersion(): string {
  if (cachedVersion.length > 0) {
    return cachedVersion;
  }
  try {
    cachedVersion = bundleManager.getBundleInfoForSelfSync(0).versionName;
  } catch (e) {
    console.error(`[opi] failed to read version: ${e}`);
    cachedVersion = 'Unknown';
  }
  return cachedVersion;
}

function toast(message: string): void {
  promptAction.showToast({ message: message, duration: 2000 });
}

/** 点链接 = 复制；IME 扩展不能 startAbility 拉起第三方应用（SDK 错误 16000069）。 */
function copyLink(url: string): void {
  try {
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      toast(t('Link copied'));
    }).catch(() => {
      toast(t('Copy failed'));
    });
  } catch (e) {
    console.error(`[opi] failed to copy link: ${e}`);
    toast(t('Copy failed'));
  }
}

@Component
export struct AboutPanel {
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  /** 订阅语言键：切换后本页 t(...) 的文案当帧重渲染。 */
  @StorageLink('opiLang') lang: number = 0;
  @State creditsOpen: boolean = false;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  aboutToAppear(): void {
    ensureLanguage();
  }

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  @Builder
  Para(text: string, accent: boolean = false) {
    Text(text)
      .fontSize(this.elder === 1 ? 14 : 12)
      .fontColor(accent ? this.pal().accent : this.pal().panelFg)
      .width('100%').margin({ top: 3 })
      .onClick(() => {
        if (accent) {
          copyLink(text);
        }
      })
  }

  @Builder
  LinkRow(label: string, url: string) {
    Text(label)
      .fontSize(this.elder === 1 ? 14 : 12)
      .fontColor(this.pal().accent)
      .width('100%').margin({ top: 4 })
      .onClick(() => {
        copyLink(url);
      })
  }

  @Builder
  Head(text: string) {
    Text(text)
      .fontSize(this.elder === 1 ? 14 : 12).fontWeight(FontWeight.Bold)
      .fontColor(this.pal().panelFg).width('100%').margin({ top: 8 })
  }

  build() {
    Column() {
      PanelHeader({
        title: t('About'),
        onClose: () => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        Column() {
          this.Para(t(ABOUT_INTRO))
          this.Head(t('Version'))
          this.Para(`v${t(appVersion())}`)
          this.Head(t('Update'))
          UpdateSection({ currentVersion: appVersion() })
          this.Head(t('Copyright'))
          this.Para(t('© 2026-2027 erik.xyz · code under the MIT license (full text in the repository LICENSE); dictionary data is licensed separately from the code'))
          this.Head(t('Emoji data'))
          this.Para(t('Emoji from OpenMoji (CC BY-SA 4.0); kaomoji from rime_kaomoji_dict (MIT); opi stickers/icons are proprietary project assets and require a license for commercial use'))
          this.Head(t('Links'))
          this.LinkRow(t('Homepage'), ABOUT_HOME_URL)
          this.LinkRow(t('GitHub project'), ABOUT_PROJECT_URL)
          this.LinkRow(t('Blog'), ABOUT_BLOG_URL)
          this.LinkRow(t('Privacy policy'), ABOUT_PRIVACY_URL)
          this.Para(t('The HarmonyOS IME extension cannot open a browser directly; tap the link to copy the address and open it in a browser.'))
          // 开源致谢（2026-11-02，2026-11-03 折叠）：条目在 Credits.ets，本面板 Scroll 可滚。
          Text(this.creditsOpen ? t('Hide open-source credits') : t('Show open-source credits (Rust/crates, dictionaries, platforms, emoji, speech, LocalSend)'))
            .fontSize(this.elder === 1 ? 14 : 12).fontColor(this.pal().accent)
            .width('100%').margin({ top: 8 })
            .onClick(() => { this.creditsOpen = !this.creditsOpen; })
          if (this.creditsOpen) {
            ForEach(OPEN_SOURCE_CREDITS, (section: CreditSection) => {
              this.Para(t('[') + t(section.title) + t(']'))
              ForEach(section.items, (item: string) => {
                this.Para('· ' + t(item))
              }, (item: string) => item)
            }, (section: CreditSection) => section.title)
          }
        }
        .width('100%').padding({ left: 14, right: 14, bottom: 10 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(scenePanelBg(this.pal().panelBg))
  }
}

// ---------------------------------------------------------------- 输入模式

@Component
export struct InputModePanel {
  @StorageLink('opiLayout') layout: number = 0;
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  private ctrl: KeyboardController = KeyboardController.getInstance();

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  build() {
    Column() {
      PanelHeader({
        title: 'Input mode', hint: 'Tap to switch',
        onClose: () => {
          this.ctrl.closePanel();
        }
      })
      Scroll() {
        // Flex 折行 + 可滚动（Android FlowRow）：320vp 窄屏与长辈字号下都不裁项。
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(INPUT_MODES, (m: InputMode, i: number) => {
            Text(t(m.label))
              .fontSize(this.elder === 1 ? 17 : 14)
              .fontColor(i === currentModeIndex() ? this.pal().highlightFg : this.pal().panelFg)
              .backgroundColor(i === currentModeIndex() ? this.pal().highlightBg : this.pal().keyBg)
              .borderRadius(6).textAlign(TextAlign.Center)
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .margin({ left: 4, right: 4, top: 5 })
              .onClick(() => {
                this.ctrl.selectInputMode(i);
              })
          }, (m: InputMode, i: number) => `im-${i}`)
        }.width('100%').padding({ left: 8, right: 8, bottom: 8 })
      }.layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(scenePanelBg(this.pal().panelBg))
  }
}
