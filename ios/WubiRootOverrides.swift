// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 五笔长按选根（2027-01-02）：长按字母键选字根后进入编码组合（与点该键同路），
// 只把所选字根记到 buffer 位置供预览显示，**不**把字根直接 insertText 到文本框。

import UIKit

extension KeyboardViewController {
    func keyboardLayout(_ layout: KeyboardLayout, didSelectWubiRoot root: String, letter: String) {
        let index = engine.buffer().count
        wubiRootOverrides[index] = root
        guard let scalar = letter.unicodeScalars.first else { return }
        let spec = KeySpec(letter, keyval: OpiKey.printable(scalar), fallback: .text(letter))
        keyboardLayout(layout, didPress: spec, longPress: false)
        keyboardLayout(layout, didRelease: spec)
    }
}
