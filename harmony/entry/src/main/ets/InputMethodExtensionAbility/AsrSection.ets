// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 设置页「语音输入」区块：开关 + 模型状态 + 按需下载（进度/重试）。
// 所有档位都不随包模型，只从这里按需下载。

import * as AsrModels from './AsrModels';
import * as AsrVoice from './AsrVoice';
import * as SettingsStore from './SettingsStore';
import { t } from './I18n';
import { Palette, paletteFor } from './Palette';

@Component
export struct AsrSection {
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;
  @StorageLink('opiLang') lang: number = 0;
  @State on: boolean = false;
  @State phase: number = AsrModels.ModelPhase.Missing;
  @State done: number = 0;
  @State total: number = AsrModels.TOTAL_BYTES;
  @State reason: string = '';
  private timer: number = -1;

  aboutToAppear(): void {
    this.on = AsrVoice.isEnabled();
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 500);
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

  private refresh(): void {
    const st: AsrModels.ModelStatus | null = AsrVoice.modelStatus();
    if (st === null) {
      this.phase = AsrModels.ModelPhase.Missing;
      this.reason = '';
      return;
    }
    this.phase = st.phase as number;
    this.done = st.doneBytes;
    this.total = st.totalBytes;
    this.reason = st.message;
  }

  private toggle(): void {
    this.on = !this.on;
    SettingsStore.saveBool(SettingsStore.BOOL_VOICE, this.on);
    AsrVoice.setEnabled(this.on);
    this.refresh();
  }

  private percent(): number {
    if (this.total <= 0) {
      return 0;
    }
    return Math.min(100, Math.floor(this.done * 100 / this.total));
  }

  private statusText(): string {
    switch (this.phase as AsrModels.ModelPhase) {
      case AsrModels.ModelPhase.Ready:
        return t('Ready');
      case AsrModels.ModelPhase.Downloading:
        return `${t('Downloading model')} ${this.percent()}%`;
      case AsrModels.ModelPhase.Failed:
        return this.reason.length > 0 ? t(this.reason) : t('Voice model unavailable');
      default:
        return t('Not downloaded') + t(' (') + `${Math.ceil(this.total / 1048576)}` + ' MB' + t(')');
    }
  }

  private ready(): boolean {
    return this.phase === (AsrModels.ModelPhase.Ready as number);
  }

  build() {
    Column() {
      Row() {
        Column() {
          Text(t('Enable voice input'))
            .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
          Text(t('On-device recognition; audio is never uploaded; a mic appears on the keyboard toolbar when enabled'))
            .fontSize(this.elder === 1 ? 12 : 11).fontColor(this.pal().dimFg)
            .margin({ top: 2 }).maxLines(2)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.on })
          .selectedColor(this.pal().accent)
          .onChange((isOn: boolean) => {
            if (isOn !== this.on) {
              this.toggle();
            }
          })
      }
      .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })

      if (this.on) {
        Row() {
          Text(t('Model'))
            .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
          Text(this.statusText())
            .fontSize(this.elder === 1 ? 14 : 12)
            .fontColor(this.phase === (AsrModels.ModelPhase.Failed as number)
              ? this.pal().accent : this.pal().dimFg)
            .layoutWeight(1).textAlign(TextAlign.End).margin({ left: 8 })
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%').padding({ left: 14, right: 14, top: 6, bottom: 6 })

        if (this.phase === (AsrModels.ModelPhase.Downloading as number)) {
          Progress({ value: this.done, total: this.total, type: ProgressType.Linear })
            .width('100%').padding({ left: 14, right: 14 })
            .color(this.pal().accent)
        } else if (!this.ready()) {
          Button(this.phase === (AsrModels.ModelPhase.Failed as number)
            ? t('Retry download') : t('Download voice models'))
            .fontSize(13).height(32).margin({ left: 14, right: 14, top: 4, bottom: 8 })
            .backgroundColor(this.pal().accent).fontColor(this.pal().highlightFg)
            .onClick(() => {
              AsrVoice.downloadModel();
              this.refresh();
            })
        }
      }
    }
    .width('100%')
  }
}
