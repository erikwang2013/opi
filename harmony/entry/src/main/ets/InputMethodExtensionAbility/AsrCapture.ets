// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 语音采集器的创建/释放（从 AsrVoice.ets 拆出守 500 行门禁）。

import { audio } from '@kit.AudioKit';

export async function releaseCapturer(c: audio.AudioCapturer): Promise<void> {
  try {
    await c.stop();
  } catch (e) {
    // 已停止/未启动
  }
  try {
    await c.release();
  } catch (e) {
    // 已释放
  }
}

export async function openCapture(): Promise<audio.AudioCapturer> {
  const options: audio.AudioCapturerOptions = {
    streamInfo: {
      samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_16000,
      channels: audio.AudioChannel.CHANNEL_1,
      sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
      encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
    },
    capturerInfo: {
      source: audio.SourceType.SOURCE_TYPE_MIC,
      capturerFlags: 0
    }
  };
  return await audio.createAudioCapturer(options);
}
