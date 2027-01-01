// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 传输页的「接收目录」卡片（从 TransferViewController 拆出守 500 行）。

import UIKit

extension TransferViewController {
    func addSaveDirCard() {
        let field = UITextField()
        field.text = opiTransferSaveSubdir()
        field.placeholder = HostText.t("Subfolder under Documents/opi; leave empty for the default")
        field.borderStyle = .roundedRect
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.clearButtonMode = .whileEditing
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let save = makeSmallButton(HostText.t("Save folder")) { [weak self, weak field] in
            guard let self, let field else { return }
            if let error = opiTransferSetSaveSubdir(field.text ?? "") {
                self.alert(HostText.t(error))
            } else {
                self.reload()
            }
        }
        let auto = UISwitch()
        auto.isOn = opiTransferAutoAccept()
        auto.addTarget(self, action: #selector(autoAcceptChanged(_:)), for: .valueChanged)
        addCard([
            makeLabel(HostText.t("Receive folder"), style: .headline),
            makeRow([field, save], equal: false),
            makeNote(HostText.t("Received files go to Documents/opi/<subfolder>/<first 8 chars of transfer ID>; leave empty for Documents/opi.")
                     + HostText.t("The iOS sandbox does not allow arbitrary absolute paths.")),
            makeRow([makeLabel(HostText.t("Default receive"), style: .body), auto], equal: false),
            makeNote(HostText.t("When on, transfers from paired devices are accepted and saved to the receive folder above without asking.")),
        ])
    }

    @objc func autoAcceptChanged(_ sender: UISwitch) {
        opiTransferSetAutoAccept(sender.isOn)
    }

    func startServiceIfEnabled() {
        if opiTransferEnabled() { service.start() }
    }

    @objc func transferEnabledChanged(_ sender: UISwitch) {
        opiTransferSetEnabled(sender.isOn)
        if sender.isOn { service.start() } else { service.stop() }
        reload()
    }
}
