// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 空缓冲/英文模式的回车直通（从 KeyboardController.ets 拆出守 500 行门禁）：
// 引擎对空缓冲回车答 PassThrough，键盘层必须按编辑器声明的 enterKeyType 调
// sendKeyFunction 把回车交还给宿主（API 19 只有异步形态）。

import { inputMethodEngine } from '@kit.IMEKit';
import { BusinessError } from '@kit.BasicServicesKit';

export function sendEnterToEditor(client: inputMethodEngine.InputClient | null): void {
  if (client === null) {
    return;
  }
  let action: number = inputMethodEngine.ENTER_KEY_TYPE_UNSPECIFIED;
  try {
    const attr: inputMethodEngine.EditorAttribute = client.getEditorAttributeSync();
    if (typeof attr.enterKeyType === 'number' && attr.enterKeyType >= 0) {
      action = attr.enterKeyType;
    }
  } catch (e) {
    // 编辑器属性不可用：保持 UNSPECIFIED，宿主按默认回车处理
  }
  client.sendKeyFunction(action).then((_ok: boolean): void => {}, (_e: BusinessError): void => {
    console.error('[opi] sendKeyFunction failed');
  });
}
