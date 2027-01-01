// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 顶部两行（对齐 Android ImeScreen 的「拼音行 + 候选/工具条共用槽」）：
//   Row1  = 拼音行；空闲时是随机多形态宠物条（Android PetStrip）。
//   Row2  = 有缓冲/候选 → 候选栏；否则 → 工具条（图标：表情/皮肤/输入/键盘/设置/关于/收起）。
// 面板视图（view != 0）不画 Row1，只留工具条 —— 与 Android 的面板视图一致。
// 平铺候选（opiTiled）时只画 Row1，候选/工具条槽与键区让给 CandidateTiled。
//
// 候选不显示序号（Android 2026-10-17 裁决：手机字母盘没有数字行，序号没有对应动作）。
// 候选栏不画 ‹ ›（Android 平铺视图上线后撤掉）：右侧 ⌄ 展开平铺、上下滑翻页；
// 长按候选 = 从用户词表删词（Android CandidateBar onLongPress）。

import * as AsrVoice from './AsrVoice';
import { OpiMode } from './OpiEngine';
import { KeyboardController } from './KeyboardController';
import { INPUT_MODES, lastChineseModeIndex, OpiScheme, wubiStyle } from './InputModes';
import { t } from './I18n';
import { PanelView } from './KeyboardModes';
import { OpiPet, PetMood, petMood, petStripSelection } from './OpiPet';
import { Palette, paletteFor, sceneBarBg } from './Palette';
import { clearWubiRoots, wubiRootOverrides, wubiRootsText } from './WubiRoots';
import { stickerDataUri } from './PetStickerImages';

const PET_SIZE_IN_BAR: number = 30;
const PET_FORM_HOLD_MS: number = 2800;
/** 工具条图标按钮的点击区上限（vp）；实际按面板宽度收缩（悬浮模式 = 86% 屏宽）。 */
const TOOL_ICON_SIZE: number = 36;
/** 宠物块（24 + 左右 margin）+ 英文态「中」键的预留宽度：算图标宽度时必须先扣掉。 */
const TOOLBAR_FIXED_VP: number = 62;
const TOOL_ICON_COUNT: number = 7;

function petStickerName(mood: PetMood): string {
  switch (mood) {
    case PetMood.Waiting: return 'waiting';
    case PetMood.Puzzled: return 'puzzled';
    case PetMood.Crying: return 'crying';
    case PetMood.Terrified: return 'terrified';
    case PetMood.Angry: return 'angry';
    case PetMood.Coquettish: return 'coquettish';
    case PetMood.Cute: return 'cute';
    case PetMood.Pleasing: return 'pleasing';
    case PetMood.Knocking: return 'knocking';
    case PetMood.FacePalm: return 'face-palm';
    case PetMood.TongueOut: return 'tongue-out';
    default: return 'idle';
  }
}

@Component
export struct TopBar {
  @StorageLink('opiBuffer') buffer: string = '';
  @StorageLink('opiDisplayBuffer') displayBuffer: string = '';
  @StorageLink('opiReadings') readings: string[] = [];
  @StorageLink('opiLayout') layout: number = 0;
  @StorageLink('opiCandidates') @Watch('onCandidatesChanged') candidates: string[] = [];
  @StorageLink('opiMode') mode: number = OpiMode.Pinyin as number;
  @StorageLink('opiLearner') learner: number = 1;
  @StorageLink('opiView') view: number = 0;
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  @StorageLink('opiTiled') tiled: number = 0;
  @StorageLink('opiAssociation') association: number = 0;
  /** 0=语音关闭（不显示麦克风）；2=准备 3=录音 4=识别 5=错误（显示状态条）。 */
  @StorageLink('opiVoice') voice: number = 0;
  @StorageLink('opiVoiceMsg') voiceMsg: string = '';
  /** 1 = 「跨设备传输」设置开启：设置齿轮前多一个传输图标。 */
  @StorageLink('opiTransfer') transfer: number = 0;

  @State petForms: PetMood[] = petStripSelection(Math.random);
  /** 工具条实测宽度（vp）：图标按它收缩，避免悬浮/单手+悬浮时挤掉收起键。 */
  @State barWidth: number = 360;
  private petTimer: number = -1;
  private candidatesScroller: Scroller = new Scroller();
  private ctrl: KeyboardController = KeyboardController.getInstance();

  /** 候选整批换新 → 滚动回起点（Android CandidateBar 同款，否则头几个候选留在视口外）。 */
  onCandidatesChanged(): void {
    this.candidatesScroller.scrollEdge(Edge.Start);
  }

  aboutToAppear(): void {
    this.petTimer = setInterval(() => {
      this.petForms = petStripSelection(Math.random);
    }, PET_FORM_HOLD_MS);
  }

  aboutToDisappear(): void {
    if (this.petTimer !== -1) {
      clearInterval(this.petTimer);
      this.petTimer = -1;
    }
  }

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  private mood(): PetMood {
    return petMood(this.buffer, this.candidates.length, this.learner === 1,
      this.ctrl.dictionaryDegraded());
  }

  /**
   * 拼音行文本：优先**显示用**缓冲（9 键带分词 `ni'hao`）；读数为空（9 键整段
   * 无匹）**留空、不退回数字缓冲** —— 9 键的 buffer 是 `468` 这类按键编码，
   * 退回去会把拼音行画成数字（2026-10-24 用户报障，Android 同款修复）。
   * ⚠️ 行为判定（退格/空格/回车）仍读 `buffer` —— 两个出口别合并。
   */
  private composingText(): string {
    let raw: string = this.buffer;
    if (this.displayBuffer.length > 0) {
      raw = this.displayBuffer;
    } else {
      const nine: boolean = this.layout >= 0 && this.layout < INPUT_MODES.length
        && INPUT_MODES[this.layout].scheme === OpiScheme.Nine;
      if (nine) {
        // 显示串偶发为空时用候选读音兜底；仍空就留空行（绝不落数字）。
        raw = this.readings.length > 0 ? this.readings[0] : '';
      }
    }
    // 纯五笔：码串换成字根组合（长按选根优先）；混输/其余方案原样显示。
    const pureWubi: boolean = this.layout >= 0 && this.layout < INPUT_MODES.length
      && INPUT_MODES[this.layout].scheme === OpiScheme.Wubi && wubiStyle() === 0;
    if (!pureWubi) {
      clearWubiRoots();
      return raw;
    }
    return wubiRootsText(raw, wubiRootOverrides(raw.length));
  }

  /** 槽位是否算「输入中」（Android `composingRowActive`）：数字缓冲/候选也算，
   * 只是 9 键无匹时这行的**文本**为空，槽位不能切回宠物条。 */
  private composing(): boolean {
    return this.displayBuffer.length > 0 || this.buffer.length > 0
      || this.candidates.length > 0;
  }

  private idlePetStrip(): boolean {
    return this.view === 0 && !this.composing() && this.candidates.length === 0;
  }

  private showCandidates(): boolean {
    // 英文**空闲**（无缓冲、无候选）显示工具条，不是 EN 条 —— Android `englishIdle` 同款。
    return this.view === 0 && (this.composing() || this.candidates.length > 0);
  }

  /** 平铺视图占满拼音行以下的整块（Android ImeScreen 的 CANDIDATES_TILED 分支）。 */
  private inTiled(): boolean {
    return this.view === 0 && this.tiled === 1;
  }

  private stripPetSize(): number {
    const n: number = this.petForms.length;
    if (n >= 10) {
      return 18;
    }
    if (n >= 7) {
      return 24;
    }
    return PET_SIZE_IN_BAR;
  }

  /** 图标宽度 = 均分「面板宽 - 固定块」；不低于 24vp（再小就看不清了）。 */
  private iconSize(): number {
    const count: number = TOOL_ICON_COUNT + (this.voice !== 0 ? 1 : 0)
      + (this.transfer === 1 ? 1 : 0);
    const fit: number = Math.floor((this.barWidth - TOOLBAR_FIXED_VP) / count);
    return Math.max(24, Math.min(TOOL_ICON_SIZE, fit));
  }

  private iconGlyph(): number {
    return Math.round(this.iconSize() * 0.58);
  }

  build() {
    Column() {
      if (this.view === 0 && this.mode !== (OpiMode.Symbol as number)) {
        this.ComposingRow()
      }
      if (!this.inTiled()) {
        if (this.voice >= 2) {
          this.VoiceStrip()
        }
        if (this.showCandidates()) {
          this.CandidateRow()
        } else {
          this.Toolbar()
        }
      }
    }
    .width('100%')
  }

  @Builder
  ComposingRow() {
    Row() {
      if (this.idlePetStrip()) {
        Row() {
          ForEach(this.petForms, (m: PetMood, index: number) => {
            Image(stickerDataUri(petStickerName(m)))
              .width(this.stripPetSize()).height(this.stripPetSize())
              .objectFit(ImageFit.Contain).margin({ left: 2, right: 2 })
          }, (m: PetMood, index: number) => `${index}-${m}`)
        }
        .layoutWeight(1).justifyContent(FlexAlign.SpaceEvenly)
        .onClick(() => {
          this.ctrl.toggleLearner();
        })
      } else {
        // 拼音可能比屏幕宽：不省略，横向滑动看完整串（2026-10-23 用户裁决）。
        Scroll() {
          Text(this.composing() ? this.composingText() : ' ')
            .fontSize(this.elder === 1 ? 20 : 17)
            .fontColor(this.pal().bufferFg)
            .padding({ left: 12, right: 12 }).maxLines(1)
            .textOverflow({ overflow: TextOverflow.None })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)
      }
      if (this.learner === 0) {
        Text(t('No matching word model')).fontSize(12).fontColor(this.pal().accent).margin({ right: 12 })
          .onClick(() => {
            this.ctrl.toggleLearner();
          })
      }
    }
    .height(32).width('100%').backgroundColor(sceneBarBg(this.pal().toolbarBg))
  }

  @Builder
  CandidateRow() {
    Row() {
      // 英文无候选 = 模式条（Android CandidateBar 的同一分支）。
      if (this.mode === (OpiMode.English as number) && this.candidates.length === 0) {
        Text(t('EN')).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.pal().accent)
          .padding({ left: 12, right: 8 })
        Text(t('Letters commit directly')).fontSize(13).fontColor(this.pal().dimFg).layoutWeight(1)
      } else {
        Scroll(this.candidatesScroller) {
          Row() {
            ForEach(this.candidates, (item: string, index: number) => {
              Text(item)
                .fontSize(this.elder === 1 ? 24 : 22).fontColor(this.pal().keyFg)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .onClick(() => {
                  this.ctrl.tapCandidate(index);
                })
                .gesture(LongPressGesture({ repeat: false, duration: 500 }).onAction(() => {
                  this.ctrl.removeCandidateWord(item);
                }))
            }, (item: string, index: number) => `${index}-${item}`)
            if (this.candidates.length === 0 && this.buffer.length > 0) {
              Row() {
                OpiPet({
                  mood: this.mood(), petSize: PET_SIZE_IN_BAR,
                  dark: this.dark === 1, forceLegend: false
                })
                Text(t('No match')).fontSize(13).fontColor(this.pal().dimFg).margin({ left: 8 })
              }.padding({ left: 8 })
            }
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .layoutWeight(1)
      }

      // ⌄ 展开平铺候选（Android CandidateBar：只在有候选时出现）。
      if (this.candidates.length > 0) {
        this.IconButton($r('sys.symbol.chevron_down'), 'Expand candidates', () => {
          this.ctrl.expandTiled();
        })
      }
      if (this.mode === (OpiMode.English as number)) {
        this.HiddenChinese()
      }
    }
    .height(44).width('100%').backgroundColor(sceneBarBg(this.pal().barBg))
    // 联想态点候选行空白 = 收起（Spec §5.1）。ArkUI 的 onClick 是手势竞争：
    // 子组件消费后父级不触发（文档级，真机未核）⇒ 点候选不误触本行；若真机相反改用 hitTestBehavior。
    .onClick(() => {
      if (this.association === 1) { this.ctrl.dismissAssociation(); }
    })
  }

  @Builder
  Toolbar() {
    Row() {
      OpiPet({
        mood: this.mood(), petSize: 24, dark: this.dark === 1, forceLegend: false
      }).margin({ left: 6, right: 2 }).onClick(() => {
        this.ctrl.toggleLearner();
      })
      this.IconButton($r('sys.symbol.face_smiling'), 'Emoji', () => {
        this.ctrl.openEmoji();
      })
      this.IconButton($r('sys.symbol.paintpalette'), 'Skin', () => {
        this.ctrl.togglePanel(PanelView.Skin);
      })
      this.IconButton($r('sys.symbol.character_square'), 'Input mode', () => {
        this.ctrl.togglePanel(PanelView.InputMode);
      })
      this.IconButton($r('sys.symbol.keyboard'), 'Keyboard mode', () => {
        this.ctrl.togglePanel(PanelView.KeyboardMode);
      })
      if (this.voice !== 0) {
        this.IconButton(this.voice === 3 ? $r('sys.symbol.stop_circle_fill') : $r('sys.symbol.mic_fill'),
          this.voice === 3 ? t('Stop recording') : t('Voice input'), () => {
            if (this.voice === 3) {
              AsrVoice.stop();
            } else {
              AsrVoice.start();
            }
          })
      }
      if (this.transfer === 1) {
        this.TransferButton()
      }
      this.IconButton($r('sys.symbol.gearshape'), 'Settings', () => {
        this.ctrl.togglePanel(PanelView.Settings);
      })
      this.IconButton($r('sys.symbol.info_circle'), 'About', () => {
        this.ctrl.togglePanel(PanelView.About);
      })
      Text('').layoutWeight(1)
      if (this.mode === (OpiMode.English as number)) {
        this.HiddenChinese()
      }
      // 收起键盘压最右（Android 2026-10-10 裁决）；图标 = 向下折角，不是 ✕。
      this.IconButton($r('sys.symbol.line_below_chevron_down'), 'Hide keyboard', () => {
        this.ctrl.hideKeyboard();
      })
    }
    .height(44).width('100%').backgroundColor(sceneBarBg(this.pal().toolbarBg))
    .onAreaChange((oldValue: Area, newValue: Area) => {
      const w: number = newValue.width as number;
      if (w > 0 && w !== this.barWidth) {
        this.barWidth = w;
      }
    })
  }

  /** 录音状态条：准备/收音/识别时可取消，出错时可关闭；文案由 AsrVoice 提供。 */
  @Builder
  VoiceStrip() {
    Row() {
      SymbolGlyph(this.voice === 3 ? $r('sys.symbol.waveform') : $r('sys.symbol.mic_fill'))
        .fontSize(16)
        .fontColor([this.voice === 5 ? this.pal().accent : this.pal().toolbarFg])
      Text(this.voiceMsg)
        .fontSize(12).fontColor(this.voice === 5 ? this.pal().accent : this.pal().bufferFg)
        .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 6, right: 6 })
      if (this.voice === 3) {
        Text(t('Stop')).fontSize(13).fontColor(this.pal().accent)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            AsrVoice.stop();
          })
      }
      if (this.voice === 5) {
        Text(t('Close')).fontSize(13).fontColor(this.pal().dimFg)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            AsrVoice.dismissError();
          })
      } else {
        Text(t('Cancel')).fontSize(13).fontColor(this.pal().dimFg)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            AsrVoice.cancel();
          })
      }
    }
    .height(32).width('100%').padding({ left: 10, right: 6 })
    .backgroundColor(sceneBarBg(this.pal().barBg))
  }

  /** 跨设备传输：手机 + 电脑两个系统符号拼成一个图标（设置齿轮前）。 */
  @Builder
  TransferButton() {
    Row({ space: 1 }) {
      SymbolGlyph($r('sys.symbol.phone'))
        .fontSize(Math.round(this.iconGlyph() * 0.55))
        .fontColor([this.pal().toolbarFg])
      SymbolGlyph($r('sys.symbol.computer'))
        .fontSize(Math.round(this.iconGlyph() * 0.62))
        .fontColor([this.pal().toolbarFg])
    }
    .width(this.iconSize()).height(this.iconSize())
    .justifyContent(FlexAlign.Center)
    .borderRadius(6)
    .accessibilityText(t('Cross-device transfer'))
    .onClick(() => {
      this.ctrl.togglePanel(PanelView.Transfer);
    })
  }

  @Builder
  IconButton(icon: Resource, label: string, action: () => void) {
    Column() {
      SymbolGlyph(icon)
        .fontSize(this.iconGlyph())
        .fontColor([this.pal().toolbarFg])
        .accessibilityText(t(label))
    }
    .width(this.iconSize()).height(this.iconSize())
    .justifyContent(FlexAlign.Center)
    .borderRadius(6)
    .onClick(action)
  }

  @Builder
  HiddenChinese() {
    Text(t('CN'))
      .fontSize(13).fontColor(this.pal().dimFg).padding({ left: 7, right: 7 })
      .onClick(() => {
        this.ctrl.selectInputMode(lastChineseModeIndex());
      })
  }
}
