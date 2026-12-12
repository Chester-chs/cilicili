import Foundation
import UIKit

// ISSUE79-DIAG: fork-only diagnostics overlay for Rone89/cilicili#79. Never merge upstream.
//
// The overlay lives in its own small pass-through window placed in the vertical middle of the screen, so it never
// covers the status bar, the top/bottom scroll edges or the bottom toolbar, and it never joins the video page's view
// hierarchy. While the settings panel is open the window temporarily grows to full screen.

@MainActor final class VideoDetailEdgeDiagOverlayWindow: UIWindow {
    // The app resolves its primary window through `isKeyWindow`; the overlay must never take that role.
    override var canBecomeKey: Bool { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
}

@MainActor final class VideoDetailEdgeDiagOverlay {
    private var window: VideoDetailEdgeDiagOverlayWindow?
    private var controller: VideoDetailEdgeDiagOverlayController?

    func show(in scene: UIWindowScene) {
        if let window, window.windowScene !== scene {
            window.isHidden = true
            self.window = nil
            controller = nil
        }
        if window == nil {
            let controller = VideoDetailEdgeDiagOverlayController()
            controller.onPanelVisibilityChange = { [weak self] in self?.updateWindowFrame() }
            let window = VideoDetailEdgeDiagOverlayWindow(windowScene: scene)
            window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
            window.backgroundColor = .clear
            window.rootViewController = controller
            self.window = window
            self.controller = controller
        }
        updateWindowFrame()
        if let window, window.isHidden { window.isHidden = false }
    }

    func hide(force: Bool) {
        guard let window else { return }
        if controller?.isPanelVisible == true {
            guard force else { return }
            controller?.setPanelVisible(false)
        }
        if !window.isHidden { window.isHidden = true }
    }

    func updateHUD(text: String?) { controller?.updateHUD(text: text) }

    func syncControls() { controller?.syncControls() }

    private func updateWindowFrame() {
        guard let window, let scene = window.windowScene else { return }
        let bounds = scene.coordinateSpace.bounds
        let target: CGRect
        if controller?.isPanelVisible == true {
            target = bounds
        } else {
            target = CGRect(
                x: 0, y: (bounds.height * 0.3).rounded(), width: bounds.width, height: (bounds.height * 0.4).rounded())
        }
        if window.frame != target { window.frame = target }
    }
}

@MainActor final class VideoDetailEdgeDiagOverlayController: UIViewController {
    var onPanelVisibilityChange: (() -> Void)?
    private(set) var isPanelVisible = false

    private let toggleButton = UIButton(type: .system)
    private let hudBackground = UIView()
    private let hudLabel = UILabel()
    private var hudText: String?
    private let panelView = UIView()
    private let panelScrollView = UIScrollView()
    private let panelStack = UIStackView()
    private let currentLabel = UILabel()
    private let topSwitch = UISwitch()
    private let topStyleControl = UISegmentedControl()
    private let bottomSwitch = UISwitch()
    private let hostControl = UISegmentedControl()
    private let inactiveSwitch = UISwitch()
    private let revertOverridesSwitch = UISwitch()
    private let toolbarFollowsSwitch = UISwitch()
    private let windowDarkSwitch = UISwitch()
    private let hudSwitch = UISwitch()
    private let frameSwitch = UISwitch()
    private let copyButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private var presetButtons: [(preset: VideoDetailEdgeDiagPreset, button: UIButton)] = []

    private var diagnostics: VideoDetailEdgeEffectDiagnostics { .shared }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .all }

    override func loadView() {
        view = UIView()
        view.backgroundColor = .clear
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureToggleButton()
        configureHUD()
        configurePanel()
        syncControls()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = view.bounds
        toggleButton.isHidden = isPanelVisible
        panelView.isHidden = !isPanelVisible
        let buttonSize: CGFloat = 40
        toggleButton.frame = CGRect(
            x: bounds.width - buttonSize - 6, y: ((bounds.height - buttonSize) / 2).rounded(), width: buttonSize,
            height: buttonSize)
        layoutHUD(in: bounds)
    }

    // MARK: Public

    func setPanelVisible(_ visible: Bool) {
        guard isPanelVisible != visible else { return }
        isPanelVisible = visible
        diagnostics.log(visible ? "打开诊断面板" : "关闭诊断面板")
        if isViewLoaded { syncControls() }
        onPanelVisibilityChange?()
        view.setNeedsLayout()
    }

    func updateHUD(text: String?) {
        hudText = text
        guard isViewLoaded else { return }
        if let text, hudLabel.text != text { hudLabel.text = text }
        layoutHUD(in: view.bounds)
    }

    func syncControls() {
        guard isViewLoaded else { return }
        let options = diagnostics.options
        topSwitch.isOn = options.topEnabled
        topStyleControl.selectedSegmentIndex = options.topStyle.rawValue
        topStyleControl.isEnabled = options.topEnabled
        bottomSwitch.isOn = options.bottomEnabled
        hostControl.selectedSegmentIndex = options.hostAppearance.rawValue
        inactiveSwitch.isOn = options.hidesInactiveTabEffects
        revertOverridesSwitch.isOn = options.revertsPageAppearanceOverrides
        toolbarFollowsSwitch.isOn = options.toolbarFollowsPageAppearance
        windowDarkSwitch.isOn = options.disablesWindowDarkOverride
        hudSwitch.isOn = diagnostics.showsHUD
        frameSwitch.isOn = diagnostics.samplesFrameTiming
        currentLabel.numberOfLines = 0
        currentLabel.text =
            "当前方案：\(VideoDetailEdgeDiagPreset.name(for: options))\n滚动视图扫描：\(diagnostics.lastScanSummary)"
        let matched = VideoDetailEdgeDiagPreset.matching(options)
        for entry in presetButtons {
            var configuration =
                entry.preset == matched ? UIButton.Configuration.filled() : UIButton.Configuration.gray()
            configuration.title = entry.preset.shortTitle
            configuration.buttonSize = .small
            entry.button.configuration = configuration
        }
    }

    // MARK: Building

    private func configureToggleButton() {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "诊"
        configuration.baseBackgroundColor = UIColor.systemIndigo.withAlphaComponent(0.85)
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .capsule
        configuration.contentInsets = .zero
        toggleButton.configuration = configuration
        toggleButton.accessibilityLabel = "Issue 79 诊断面板"
        toggleButton.addTarget(self, action: #selector(togglePanel), for: .touchUpInside)
        view.addSubview(toggleButton)
    }

    private func configureHUD() {
        hudBackground.backgroundColor = UIColor.black.withAlphaComponent(0.62)
        hudBackground.layer.cornerRadius = 8
        hudBackground.isUserInteractionEnabled = false
        hudBackground.isHidden = true
        hudLabel.numberOfLines = 0
        hudLabel.font = .monospacedSystemFont(ofSize: 9.5, weight: .regular)
        hudLabel.textColor = .white
        hudBackground.addSubview(hudLabel)
        view.addSubview(hudBackground)
    }

    private func layoutHUD(in bounds: CGRect) {
        let visible = !isPanelVisible && hudText != nil
        if hudBackground.isHidden == visible { hudBackground.isHidden = !visible }
        guard visible else { return }
        let maxWidth = max(bounds.width - 60, 120)
        let fitting = hudLabel.sizeThatFits(CGSize(width: maxWidth - 12, height: .greatestFiniteMagnitude))
        let height = min(fitting.height + 10, max(bounds.height - 8, 20))
        hudBackground.frame = CGRect(x: 6, y: 4, width: min(fitting.width + 12, maxWidth), height: height)
        hudLabel.frame = hudBackground.bounds.insetBy(dx: 6, dy: 5)
    }

    private func configurePanel() {
        panelView.backgroundColor = .systemBackground
        panelView.layer.cornerRadius = 16
        panelView.layer.cornerCurve = .continuous
        panelView.isHidden = true
        panelView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panelView)

        panelScrollView.translatesAutoresizingMaskIntoConstraints = false
        panelScrollView.alwaysBounceVertical = true
        panelView.addSubview(panelScrollView)

        panelStack.axis = .vertical
        panelStack.spacing = 12
        panelStack.translatesAutoresizingMaskIntoConstraints = false
        panelScrollView.addSubview(panelStack)

        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            panelView.topAnchor.constraint(equalTo: guide.topAnchor, constant: 8),
            panelView.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -8),
            panelView.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 12),
            panelView.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12),
            panelScrollView.topAnchor.constraint(equalTo: panelView.topAnchor),
            panelScrollView.bottomAnchor.constraint(equalTo: panelView.bottomAnchor),
            panelScrollView.leadingAnchor.constraint(equalTo: panelView.leadingAnchor),
            panelScrollView.trailingAnchor.constraint(equalTo: panelView.trailingAnchor),
            panelStack.topAnchor.constraint(equalTo: panelScrollView.contentLayoutGuide.topAnchor, constant: 16),
            panelStack.bottomAnchor.constraint(equalTo: panelScrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            panelStack.leadingAnchor.constraint(equalTo: panelScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            panelStack.trailingAnchor.constraint(
                equalTo: panelScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            panelStack.widthAnchor.constraint(equalTo: panelScrollView.frameLayoutGuide.widthAnchor, constant: -32),
        ])

        let title = UILabel()
        title.text = "Issue #79 诊断面板"
        title.font = .preferredFont(forTextStyle: .headline)
        panelStack.addArrangedSubview(title)

        let hint = UILabel()
        hint.numberOfLines = 0
        hint.font = .preferredFont(forTextStyle: .footnote)
        hint.textColor = .secondaryLabel
        hint.text =
            "第2轮：请在浅色模式下依次试 A、F1、F2、F3。选一个方案后点「关闭面板」，在同一个视频上照平时的方式上下滑动，"
            + "看屏幕顶部和底部还有没有条纹，每个方案在「播放中」和「暂停后」各试一次。"
            + "F3 可能让播放时顶部状态栏文字变暗，请顺便留意状态栏是否还看得清。"
        panelStack.addArrangedSubview(hint)

        currentLabel.font = .preferredFont(forTextStyle: .subheadline)
        panelStack.addArrangedSubview(currentLabel)

        panelStack.addArrangedSubview(sectionLabel("快速方案"))
        let presetRows: [[VideoDetailEdgeDiagPreset]] = [[.a, .f1, .f2, .f3], [.b, .c, .d], [.e1, .e2, .e3]]
        for row in presetRows {
            let stack = UIStackView()
            stack.axis = .horizontal
            stack.spacing = 8
            stack.distribution = .fillEqually
            for preset in row {
                let button = UIButton(type: .system)
                button.tag = presetButtons.count
                button.accessibilityLabel = preset.title
                button.addTarget(self, action: #selector(presetTapped(_:)), for: .touchUpInside)
                stack.addArrangedSubview(button)
                presetButtons.append((preset: preset, button: button))
            }
            panelStack.addArrangedSubview(stack)
        }
        let legend = UILabel()
        legend.numberOfLines = 0
        legend.font = .preferredFont(forTextStyle: .caption1)
        legend.textColor = .secondaryLabel
        legend.text = VideoDetailEdgeDiagPreset.allCases.map(\.title).joined(separator: "；")
        panelStack.addArrangedSubview(legend)

        panelStack.addArrangedSubview(sectionLabel("单项开关"))
        for control in [
            topSwitch, bottomSwitch, inactiveSwitch, revertOverridesSwitch, toolbarFollowsSwitch, windowDarkSwitch,
        ] {
            control.addTarget(self, action: #selector(optionsChanged), for: .valueChanged)
        }
        for style in VideoDetailEdgeDiagTopStyle.allCases {
            topStyleControl.insertSegment(withTitle: style.title, at: style.rawValue, animated: false)
        }
        for appearance in VideoDetailEdgeDiagHostAppearance.allCases {
            hostControl.insertSegment(withTitle: appearance.title, at: appearance.rawValue, animated: false)
        }
        topStyleControl.addTarget(self, action: #selector(optionsChanged), for: .valueChanged)
        hostControl.addTarget(self, action: #selector(optionsChanged), for: .valueChanged)
        panelStack.addArrangedSubview(switchRow("顶部原生边缘效果", topSwitch))
        panelStack.addArrangedSubview(segmentRow("顶部样式", topStyleControl))
        panelStack.addArrangedSubview(switchRow("底部原生边缘效果", bottomSwitch))
        panelStack.addArrangedSubview(segmentRow("边缘效果宿主外观", hostControl))
        panelStack.addArrangedSubview(switchRow("后台Tab隐藏边缘效果", inactiveSwitch))
        panelStack.addArrangedSubview(switchRow("F1 撤回页面强制外观", revertOverridesSwitch))
        panelStack.addArrangedSubview(switchRow("F2 工具栏跟随页面外观", toolbarFollowsSwitch))
        panelStack.addArrangedSubview(switchRow("F3 窗口不强制深色", windowDarkSwitch))

        panelStack.addArrangedSubview(sectionLabel("记录"))
        hudSwitch.addTarget(self, action: #selector(recordingChanged), for: .valueChanged)
        frameSwitch.addTarget(self, action: #selector(recordingChanged), for: .valueChanged)
        panelStack.addArrangedSubview(switchRow("显示状态浮层", hudSwitch))
        panelStack.addArrangedSubview(switchRow("记录帧时间（滚动时）", frameSwitch))

        configureActionButton(copyButton, title: "复制日志", action: #selector(copyTapped))
        configureActionButton(shareButton, title: "分享日志文件", action: #selector(shareTapped))
        let scanButton = UIButton(type: .system)
        configureActionButton(scanButton, title: "扫描滚动视图", action: #selector(scanTapped))
        let clearButton = UIButton(type: .system)
        configureActionButton(clearButton, title: "清空日志", action: #selector(clearTapped))
        panelStack.addArrangedSubview(buttonRow([scanButton, clearButton]))
        panelStack.addArrangedSubview(buttonRow([copyButton, shareButton]))

        let closeButton = UIButton(type: .system)
        var closeConfiguration = UIButton.Configuration.filled()
        closeConfiguration.title = "关闭面板"
        closeConfiguration.buttonSize = .large
        closeButton.configuration = closeConfiguration
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        panelStack.addArrangedSubview(closeButton)
    }

    private func sectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFont.preferredFont(forTextStyle: .subheadline).diagnosticsBold()
        return label
    }

    private func switchRow(_ title: String, _ control: UISwitch) -> UIView {
        let label = UILabel()
        label.text = title
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: .body)
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.setContentCompressionResistancePriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [label, control])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        return row
    }

    private func segmentRow(_ title: String, _ control: UISegmentedControl) -> UIView {
        let label = UILabel()
        label.text = title
        label.font = .preferredFont(forTextStyle: .body)
        let row = UIStackView(arrangedSubviews: [label, control])
        row.axis = .vertical
        row.spacing = 6
        return row
    }

    private func buttonRow(_ buttons: [UIButton]) -> UIView {
        let row = UIStackView(arrangedSubviews: buttons)
        row.axis = .horizontal
        row.spacing = 8
        row.distribution = .fillEqually
        return row
    }

    private func configureActionButton(_ button: UIButton, title: String, action: Selector) {
        var configuration = UIButton.Configuration.gray()
        configuration.title = title
        configuration.buttonSize = .medium
        button.configuration = configuration
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    // MARK: Actions

    @objc private func togglePanel() {
        setPanelVisible(!isPanelVisible)
    }

    @objc private func closeTapped() {
        setPanelVisible(false)
    }

    @objc private func presetTapped(_ sender: UIButton) {
        guard presetButtons.indices.contains(sender.tag) else { return }
        diagnostics.apply(preset: presetButtons[sender.tag].preset)
        syncControls()
    }

    @objc private func optionsChanged() {
        var next = diagnostics.options
        next.topEnabled = topSwitch.isOn
        next.topStyle = VideoDetailEdgeDiagTopStyle(rawValue: topStyleControl.selectedSegmentIndex) ?? .hard
        next.bottomEnabled = bottomSwitch.isOn
        next.hostAppearance =
            VideoDetailEdgeDiagHostAppearance(rawValue: hostControl.selectedSegmentIndex) ?? .pageScheme
        next.hidesInactiveTabEffects = inactiveSwitch.isOn
        next.revertsPageAppearanceOverrides = revertOverridesSwitch.isOn
        next.toolbarFollowsPageAppearance = toolbarFollowsSwitch.isOn
        next.disablesWindowDarkOverride = windowDarkSwitch.isOn
        diagnostics.setOptions(next, source: "单项开关")
        syncControls()
    }

    @objc private func recordingChanged() {
        diagnostics.setShowsHUD(hudSwitch.isOn)
        diagnostics.setSamplesFrameTiming(frameSwitch.isOn)
    }

    @objc private func scanTapped() {
        diagnostics.scanScrollViews()
        syncControls()
    }

    @objc private func clearTapped() {
        diagnostics.clearLog()
    }

    @objc private func copyTapped() {
        UIPasteboard.general.string = diagnostics.exportText()
        flash(copyButton, title: "已复制")
    }

    @objc private func shareTapped() {
        let text = diagnostics.exportText()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "cilicili-issue79-\(formatter.string(from: Date())).txt")
        do {
            try text.write(to: fileURL, atomically: true, encoding: .utf8)
        } catch {
            diagnostics.log("写入日志文件失败：\(error.localizedDescription)，已改为复制到剪贴板")
            UIPasteboard.general.string = text
            flash(copyButton, title: "已复制")
            return
        }
        let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = shareButton
        activity.popoverPresentationController?.sourceRect = shareButton.bounds
        present(activity, animated: true)
    }

    private func flash(_ button: UIButton, title: String) {
        let original = button === shareButton ? "分享日志文件" : "复制日志"
        button.configuration?.title = title
        Task { @MainActor [weak button] in
            try? await Task.sleep(for: .seconds(1.5))
            button?.configuration?.title = original
        }
    }
}

private extension UIFont {
    func diagnosticsBold() -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
