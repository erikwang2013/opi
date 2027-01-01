// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT
//
// OPI iOS 宿主 App —— 承载键盘扩展（Apple 规定扩展不能独立安装），并给出
// **真实可用**的安装/设置指引（2026-10-21 用户报障「iOS 安装后点击无设置页面」）。
//
// 为什么设置主体不在这里：宿主 App 与键盘扩展**默认没有配置 App Group**，两者
// 各有自己的容器。宿主里的开关不可能同步到键盘（反过来也一样），所以这里
// 只做「怎么启用 + 设置在哪里 + 数据与隐私」，不摆一排会撒谎的假开关。
// 语音输入是例外：宿主识别完成后经 App Group（签名构建）或带标记的剪贴板回填。
// 键盘内的设置面板（工具条齿轮）才是真正生效的那一份。
//
// 仓库仍然不手写 .xcodeproj：`scripts/apple/package-ios.sh` 用 swiftc 把
// `ios/HostApp/*.swift` 与 `ios/VoiceResultChannel.swift` 直接编成 `Opi.app/Opi`，
// 与扩展一起组装进 `Payload/Opi.app` 的 unsigned IPA。
// 没有 storyboard / nib；整个页面是滚动容器 + 卡片，支持动态字号与横屏。

import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let home = HomeViewController()
        let nav = UINavigationController(rootViewController: home)
        nav.navigationBar.prefersLargeTitles = true
        window.rootViewController = nav
        window.makeKeyAndVisible()
        self.window = window
        // 冷启动带 URL：键盘的麦克风/传输按钮在 App 未运行时走这里。
        if let url = launchOptions?[.url] as? URL {
            _ = handle(url)
        }
        return true
    }

    func application(
        _ application: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        handle(url)
    }

    private func handle(_ url: URL) -> Bool {
        switch url.scheme {
        case "opi-voice":
            showVoice(autoStart: url.host == "record")
            return true
        case "opi-transfer":
            showTransfer()
            return true
        default:
            return false
        }
    }

    private func showVoice(autoStart: Bool) {
        guard let nav = window?.rootViewController as? UINavigationController else { return }
        func push(start: Bool) {
            // 从键盘再次进入时重建页面，保证这次仍会自动开始录音。
            if nav.topViewController is VoiceViewController {
                nav.popViewController(animated: false)
            }
            nav.pushViewController(VoiceViewController(autoStart: start), animated: true)
        }
        // 自定义 URL scheme 任何 App/网页都能打开：自动录音必须先经用户确认。
        if !autoStart {
            push(start: false)
            return
        }
        let alert = UIAlertController(
            title: HostText.t("Start voice recording?"),
            message: HostText.t("An app opened Opi's voice input. Confirm to start recording."),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: HostText.t("Cancel"), style: .cancel) { _ in
            push(start: false)
        })
        alert.addAction(UIAlertAction(title: HostText.t("Continue"), style: .default) { _ in
            push(start: true)
        })
        nav.present(alert, animated: true)
    }

    private func showTransfer() {
        guard let nav = window?.rootViewController as? UINavigationController else { return }
        if nav.topViewController is TransferViewController { return }
        nav.pushViewController(TransferViewController(), animated: true)
    }
}

/// 宿主 App 唯一一屏：启用步骤 + 设置入口说明 + 数据说明 + 关于。
final class HomeViewController: UIViewController {

    private static let homeURL = "https://opi.erik.xyz"
    private static let projectURL = "https://github.com/erikwang2013/opi"
    private static let privacyURL = "https://opi.erik.xyz/privacy/index.html"

    private let scroll = UIScrollView()
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = HostText.t("Opi Input Method")
        view.backgroundColor = .systemGroupedBackground
        // 右上角直达系统设置。iOS **不允许** App 跳到「键盘」子页，
        // 只能到本 App 的设置页，所以卡片里另写了手动路径（不骗用户）。
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: HostText.t("System Settings"), style: .plain,
            target: self, action: #selector(openSystemSettings)
        )
        buildScroll()
        buildContent()
    }

    private func buildScroll() {
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        // 容器已钉在安全区上；别再让系统按安全区二次缩内容（横屏会左右错位）。
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.addSubview(stack)
        view.addSubview(scroll)
        // 2026-10-21 用户报障「安装页点不动/内容不换行」：此前 stack 只钉了
        // contentLayoutGuide 的左右，没有宽度上限，UILabel 的 intrinsic width 会把
        // 内容撑到屏外（横屏/大字号更明显）。补一条「卡片区宽 = 可视宽 − 32」，
        // 并把滚动容器钉在安全区上（刘海/横屏/导航栏都不再压内容）。
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 16
            ),
            stack.trailingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -16
            ),
            stack.topAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16
            ),
            stack.bottomAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24
            ),
            stack.widthAnchor.constraint(
                equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32
            ),
        ])
    }

    private func buildContent() {
        addHero()

        addCard(title: "Voice input", body: [
            "Tap Open Voice Input and speak; the result is inserted back into the keyboard.",
            "Uses iOS on-device speech recognition with no model download; audio is processed in memory only.",
        ])
        addPrimaryButton("Open Voice Input", action: #selector(openVoice))

        addCard(title: "Cross-device transfer", body: [
            "Discover paired devices on the same LAN and send files, folders, media, text, and plain-text clipboard.",
            "Transfers stay entirely on the LAN and go only to paired/trusted devices.",
            "Keyboard extensions cannot transfer in the background: enable the transfer entry in keyboard settings first, then tap the toolbar icon to come here.",
        ])
        addPrimaryButton("Open Cross-device Transfer", action: #selector(openTransfer))

        addCard(title: "Enable the keyboard (3 steps)", body: [
            "1. Open Settings → General → Keyboard → Keyboards → Add New Keyboard and choose “Opi Input Method”.",
            "2. Long-press the globe key in any text field and switch to “Opi Input Method”.",
            "3. On first use, allow the keyboard when the system prompts you.",
        ])
        addPrimaryButton("Open System Settings", action: #selector(openSystemSettings))
        addNote(
            "iOS does not let apps jump directly to the Keyboard settings page: the button opens the Settings home, then follow step 1 manually."
        )

        addCard(title: "Where are the settings", body: [
            "Open the Opi keyboard and tap the gear on the top toolbar (⚙, left of the hide key).",
            "Common: learning, fuzzy pinyin (per pair), typo correction, abbreviated pinyin.",
            "Keys: Chinese punctuation, Shuangpin layout, keyboard modes (one-handed / dark / elder).",
            "Appearance: 12 skins. Symbols & emoji: the “Own” sticker switch on the emoji page.",
            "Cross-device: the “show transfer entry in toolbar” switch in the clipboard section (off by default); tapping the icon opens this app.",
            "About: version, homepage, project, blog, and privacy policy links.",
        ])
        addNote(
            "The host app and keyboard extension do not share a container by default; settings do not sync between them. The actual settings that apply live only in the keyboard, so no fake switches are shown here."
        )

        addCard(title: "Data & privacy", body: [
            "Typing, candidates, and word learning all stay on-device.",
            "Speech recognition uses iOS on-device capabilities; audio is handed to the system in memory only, never written to disk, uploaded, or used to download any speech model.",
            "Learned words live only in the keyboard extension's own container and are deleted with the app; no server is involved.",
            "Voice results return through a tagged clipboard by default; the keyboard needs Full Access to read it unless a signed build enables App Group.",
            "The keyboard does not need Full Access to type; password fields are forced by the system to use the built-in keyboard.",
        ])

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "Unknown"
        addCard(title: "About", body: [
            HostText.t("Opi Input Method (opi) v") + version +
                HostText.t(" · Back to basics, a multi-platform input method for everyone."),
            "Code is MIT licensed; dictionary data is licensed separately from the code. © 2026-2027 erik.xyz",
        ])
        addLink(Self.homeURL)
        addLink(Self.projectURL)
        addLink(Self.privacyURL)

        let footer = makeLabel(
            "Open People Input · open, pure, cross-platform", style: .footnote, bold: false
        )
        footer.textAlignment = .center
        footer.textColor = .tertiaryLabel
        stack.addArrangedSubview(footer)
    }

    // MARK: - 卡片与控件

    private func addHero() {
        let icon = UIImageView(image: UIImage(systemName: "keyboard"))
        icon.contentMode = .scaleAspectFit
        icon.tintColor = .systemBlue
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let name = makeLabel("Opi Input Method", style: .largeTitle, bold: true)
        let tagline = makeLabel(
            "Back to basics: an offline input method for everyone", style: .body, bold: false
        )
        tagline.textColor = .secondaryLabel
        addCard(views: [icon, name, tagline])
    }

    private func addCard(title: String, body: [String]) {
        var views: [UIView] = [makeLabel(title, style: .headline, bold: true)]
        for line in body {
            let label = makeLabel(line, style: .body, bold: false)
            label.textColor = .secondaryLabel
            views.append(label)
        }
        addCard(views: views)
    }

    private func addCard(views: [UIView]) {
        let inner = UIStackView(arrangedSubviews: views)
        inner.axis = .vertical
        inner.spacing = 8
        inner.translatesAutoresizingMaskIntoConstraints = false
        let card = UIView()
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 12
        card.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(card)
    }

    private func addPrimaryButton(_ title: String, action: Selector) {
        let b = UIButton(type: .system)
        b.setTitle(HostText.t(title), for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        b.titleLabel?.adjustsFontForContentSizeCategory = true
        b.titleLabel?.numberOfLines = 0
        b.titleLabel?.textAlignment = .center
        b.backgroundColor = .systemBlue
        b.setTitleColor(.white, for: .normal)
        b.layer.cornerRadius = 10
        b.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        b.addTarget(self, action: action, for: .touchUpInside)
        stack.addArrangedSubview(b)
    }

    private func addNote(_ text: String) {
        let label = makeLabel(text, style: .footnote, bold: false)
        label.textColor = .tertiaryLabel
        stack.addArrangedSubview(label)
    }

    private func addLink(_ raw: String) {
        let b = UIButton(type: .system)
        b.setTitle(raw, for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .callout)
        b.titleLabel?.adjustsFontForContentSizeCategory = true
        b.titleLabel?.numberOfLines = 0
        b.titleLabel?.textAlignment = .left
        b.contentHorizontalAlignment = .leading
        b.addAction(UIAction { _ in
            guard let url = URL(string: raw) else { return }
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }, for: .touchUpInside)
        stack.addArrangedSubview(b)
    }

    private func makeLabel(
        _ text: String, style: UIFont.TextStyle, bold: Bool
    ) -> UILabel {
        let label = UILabel()
        label.text = HostText.t(text)
        label.numberOfLines = 0
        let base = UIFont.preferredFont(forTextStyle: style)
        if bold, let descriptor = base.fontDescriptor.withSymbolicTraits(.traitBold) {
            label.font = UIFont(descriptor: descriptor, size: 0)
        } else {
            label.font = base
        }
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    @objc private func openVoice() {
        navigationController?.pushViewController(VoiceViewController(autoStart: false), animated: true)
    }

    @objc private func openTransfer() {
        navigationController?.pushViewController(TransferViewController(), animated: true)
    }

    @objc private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}
