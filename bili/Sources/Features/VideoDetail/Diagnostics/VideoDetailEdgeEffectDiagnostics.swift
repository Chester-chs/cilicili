import Foundation
import SwiftUI
import UIKit

// ISSUE79-DIAG: fork-only diagnostics for Rone89/cilicili#79 (stripes at the screen edges while scrolling the
// video detail page). This file and every `ISSUE79-DIAG` hook exist only on the fork's diag/issue-79-* branch.
// Never merge them upstream; the formal fix is developed on a separate branch from upstream/main.

enum VideoDetailEdgeDiagEdge: String {
    case top = "顶"
    case bottom = "底"
}

enum VideoDetailEdgeDiagTopStyle: Int, CaseIterable {
    case hard
    case soft
    case automatic

    var effectStyle: UIScrollEdgeEffect.Style {
        switch self {
        case .hard: return .hard
        case .soft: return .soft
        case .automatic: return .automatic
        }
    }

    var title: String {
        switch self {
        case .hard: return "hard"
        case .soft: return "soft"
        case .automatic: return "automatic"
        }
    }
}

enum VideoDetailEdgeDiagHostAppearance: Int, CaseIterable {
    case pageScheme
    case followToolbar

    var title: String {
        switch self {
        case .pageScheme: return "页面外观(原版)"
        case .followToolbar: return "跟随工具栏"
        }
    }
}

struct VideoDetailEdgeDiagOptions: Equatable {
    var topEnabled = true
    var topStyle = VideoDetailEdgeDiagTopStyle.hard
    var bottomEnabled = true
    var hostAppearance = VideoDetailEdgeDiagHostAppearance.pageScheme
    var hidesInactiveTabEffects = false
    /// F1: drop the Build 816 appearance overrides (scroll host, sheet, page hosting controller, collapsed bar).
    var revertsPageAppearanceOverrides = false
    /// F2: let the bottom toolbar (the bottom edge-effect container) follow the page appearance.
    var toolbarFollowsPageAppearance = false
    /// F3: stop RootTabView from forcing the whole window dark for status-bar contrast in light mode.
    var disablesWindowDarkOverride = false

    var summary: String {
        let parts: [String] = [
            "顶部=\(topEnabled ? topStyle.title : "关")",
            "底部=\(bottomEnabled ? "soft" : "关")",
            "宿主外观=\(hostAppearance.title)",
            "后台Tab隐藏=\(hidesInactiveTabEffects ? "开" : "关")",
            "F1撤回强制外观=\(revertsPageAppearanceOverrides ? "开" : "关")",
            "F2工具栏跟随页面=\(toolbarFollowsPageAppearance ? "开" : "关")",
            "F3窗口不强制深色=\(disablesWindowDarkOverride ? "开" : "关")",
        ]
        return parts.joined(separator: " ")
    }
}

enum VideoDetailEdgeDiagPreset: String, CaseIterable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    case e1 = "E1"
    case e2 = "E2"
    case e3 = "E3"
    case f1 = "F1"
    case f2 = "F2"
    case f3 = "F3"

    var title: String {
        switch self {
        case .a: return "A 原版"
        case .b: return "B 关顶部"
        case .c: return "C 关底部"
        case .d: return "D 上下全关"
        case .e1: return "E1 宿主外观跟随工具栏"
        case .e2: return "E2 后台Tab隐藏边缘效果"
        case .e3: return "E3 顶部改soft"
        case .f1: return "F1 撤回页面强制外观"
        case .f2: return "F2 工具栏跟随页面外观"
        case .f3: return "F3 窗口不强制深色"
        }
    }

    var shortTitle: String {
        switch self {
        case .a: return "A 原版"
        case .b: return "B 关顶"
        case .c: return "C 关底"
        case .d: return "D 全关"
        case .e1: return "E1 外观"
        case .e2: return "E2 后台"
        case .e3: return "E3 soft"
        case .f1: return "F1 撤回"
        case .f2: return "F2 工具栏"
        case .f3: return "F3 窗口"
        }
    }

    var options: VideoDetailEdgeDiagOptions {
        var options = VideoDetailEdgeDiagOptions()
        switch self {
        case .a:
            break
        case .b:
            options.topEnabled = false
        case .c:
            options.bottomEnabled = false
        case .d:
            options.topEnabled = false
            options.bottomEnabled = false
        case .e1:
            options.hostAppearance = .followToolbar
        case .e2:
            options.hidesInactiveTabEffects = true
        case .e3:
            options.topStyle = .soft
        case .f1:
            options.revertsPageAppearanceOverrides = true
        case .f2:
            options.toolbarFollowsPageAppearance = true
        case .f3:
            options.disablesWindowDarkOverride = true
        }
        return options
    }

    static func matching(_ options: VideoDetailEdgeDiagOptions) -> VideoDetailEdgeDiagPreset? {
        allCases.first { $0.options == options }
    }

    static func name(for options: VideoDetailEdgeDiagOptions) -> String {
        matching(options)?.title ?? "自定义"
    }
}

struct VideoDetailEdgeDiagChromeSnapshot {
    var tabTitle: String
    var isActiveTab: Bool
    var isPausedCoverMode: Bool
    var maxTravel: CGFloat
    var outerOffset: CGFloat
    var collapsedRatio: CGFloat
    var innerVirtualOffset: CGFloat
    var topStyle: String
    var topHidden: Bool
    var topContainer: String
    var bottomStyle: String
    var bottomHidden: Bool
    var bottomContainer: String
    var hostStyle: String
    var contentStyle: String
    var toolbarStyle: String
    var toolbarOverride: String
    var windowStyle: String
    var windowOverride: String
    var collapsedBarState: String
    var layerAnimationCount: Int
    var isOnScreen: Bool
    var isDriverInteracting: Bool
    var isDriverAnimating: Bool

    var compactLine: String {
        let format: (CGFloat) -> String = { VideoDetailEdgeEffectDiagnostics.format($0) }
        let ratioText = String(format: "%.2f", Double(collapsedRatio))
        let parts: [String] = [
            "[\(tabTitle)\(isActiveTab ? "*" : "")]",
            isPausedCoverMode ? "暂停" : "播放",
            "外层=\(format(outerOffset))/\(format(maxTravel))",
            "比例=\(ratioText)",
            "内层=\(format(innerVirtualOffset))",
            "顶=\(topStyle)·\(topHidden ? "隐" : "显")·\(topContainer)",
            "底=\(bottomStyle)·\(bottomHidden ? "隐" : "显")·\(bottomContainer)",
            "宿主=\(hostStyle)",
            "内容=\(contentStyle)",
            "工具栏=\(toolbarStyle)(覆盖\(toolbarOverride))",
            "窗口=\(windowStyle)(覆盖\(windowOverride))",
            "收起栏=\(collapsedBarState)",
            "动画=\(layerAnimationCount)",
        ]
        return parts.joined(separator: " ")
    }
}

@MainActor final class VideoDetailEdgeEffectDiagnostics {
    static let shared = VideoDetailEdgeEffectDiagnostics()
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    static let optionsDidChangeNotification = Notification.Name("VideoDetailEdgeDiagOptionsDidChange")

    /// Last value the video page reported through `VideoDetailStatusBarContrastPreferenceKey` (read by RootTabView for F3).
    var lastStatusBarContrastRequest = false
    private(set) var options = VideoDetailEdgeDiagOptions()
    private(set) var showsHUD = true
    private(set) var samplesFrameTiming = true
    private(set) var lastScanSummary = "未扫描"

    private let chromes = NSHashTable<VideoDetailNestedSheetChrome>.weakObjects()
    private let containers = NSHashTable<VideoDetailSwiftUIContainerViewController>.weakObjects()
    private weak var toolbarOverrideTarget: UIToolbar?
    private var toolbarOriginalOverride: UIUserInterfaceStyle = .unspecified
    private let overlay = VideoDetailEdgeDiagOverlay()
    private let frameSampler = VideoDetailEdgeDiagFrameSampler()
    private let startTime = CACurrentMediaTime()
    private let maxLogLines = 6000
    private var logLines: [String] = []
    private var droppedLogLines = 0
    private var lastEdgeStates: [String: String] = [:]
    private var tickTimer: Timer?
    private var lastHUDText: String?
    private var lastFrameSummary = "未采样"
    private var lastScrollSampleTime: CFTimeInterval = 0
    private var lastScrollActivityTime: CFTimeInterval = 0
    private var lastMisalignedLogTime: CFTimeInterval = 0
    private var counterWindowStart = CACurrentMediaTime()
    private var edgeChangesInWindow = 0
    private var sheetUpdatesInWindow = 0
    private var misalignedInWindow = 0
    private var edgeChangesPerSecond = 0
    private var sheetUpdatesPerSecond = 0
    private var misalignedPerSecond = 0

    private init() {
        frameSampler.onHitch = { [weak self] interval, expected in
            let actualText = String(format: "%.1f", interval * 1000)
            let expectedText = String(format: "%.1f", expected * 1000)
            self?.log("卡顿 滚动回调间隔 \(actualText)ms（单帧 \(expectedText)ms）")
        }
        log("诊断启动 \(Self.buildDescription)")
    }

    // MARK: Registration

    func register(chrome: VideoDetailNestedSheetChrome) {
        guard !chromes.contains(chrome) else { return }
        chromes.add(chrome)
        log("注册 [\(chrome.diagnosticsTabTitle)]")
        startTickIfNeeded()
    }

    func unregister(chrome: VideoDetailNestedSheetChrome) {
        guard chromes.contains(chrome) else { return }
        chromes.remove(chrome)
        log("注销 [\(chrome.diagnosticsTabTitle)]")
    }

    func register(container: VideoDetailSwiftUIContainerViewController) {
        guard !containers.contains(container) else { return }
        containers.add(container)
    }

    // MARK: Options

    func setOptions(_ next: VideoDetailEdgeDiagOptions, source: String) {
        guard next != options else { return }
        let previousName = VideoDetailEdgeDiagPreset.name(for: options)
        options = next
        log("切换方案 \(previousName) → \(VideoDetailEdgeDiagPreset.name(for: next))（\(source)）\(next.summary)")
        for container in containers.allObjects { container.applyDiagnosticsHostingAppearance() }
        for chrome in chromes.allObjects { chrome.applyDiagnosticsOptionsChange() }
        syncToolbarAppearance(for: chromes.allObjects)
        NotificationCenter.default.post(name: Self.optionsDidChangeNotification, object: nil)
        overlay.syncControls()
        tick()
    }

    /// F2: keeps the navigation toolbar (container of the bottom edge effect) on the page appearance while a video
    /// page is on screen, and restores its original override otherwise.
    private func syncToolbarAppearance(for live: [VideoDetailNestedSheetChrome]) {
        let activeChrome = live.first { $0.isDiagnosticsActiveTab && $0.isDiagnosticsOnScreen }
        guard options.toolbarFollowsPageAppearance, let chrome = activeChrome, let toolbar = chrome.diagnosticsToolbar,
            let pageStyle = chrome.diagnosticsPageStyle
        else {
            restoreToolbarAppearance()
            return
        }
        if toolbarOverrideTarget !== toolbar {
            restoreToolbarAppearance()
            toolbarOverrideTarget = toolbar
            toolbarOriginalOverride = toolbar.overrideUserInterfaceStyle
        }
        if toolbar.overrideUserInterfaceStyle != pageStyle {
            toolbar.overrideUserInterfaceStyle = pageStyle
            log("工具栏外观 → \(Self.describe(pageStyle))（F2）")
        }
    }

    private func restoreToolbarAppearance() {
        guard let toolbar = toolbarOverrideTarget else { return }
        if toolbar.overrideUserInterfaceStyle != toolbarOriginalOverride {
            toolbar.overrideUserInterfaceStyle = toolbarOriginalOverride
            log("工具栏外观已恢复 → \(Self.describe(toolbarOriginalOverride))")
        }
        toolbarOverrideTarget = nil
    }

    func apply(preset: VideoDetailEdgeDiagPreset) {
        setOptions(preset.options, source: "预设")
    }

    func setShowsHUD(_ shows: Bool) {
        guard showsHUD != shows else { return }
        showsHUD = shows
        log("状态浮层 \(shows ? "显示" : "隐藏")")
        tick()
    }

    func setSamplesFrameTiming(_ samples: Bool) {
        guard samplesFrameTiming != samples else { return }
        samplesFrameTiming = samples
        log("帧时间记录 \(samples ? "开启" : "关闭")")
        if !samples { stopFrameSampling(reason: "已关闭") }
    }

    // MARK: Event recording

    func noteScroll(from chrome: VideoDetailNestedSheetChrome) {
        let now = CACurrentMediaTime()
        lastScrollActivityTime = now
        if samplesFrameTiming {
            // Passive: measures the gaps between scroll callbacks and never requests a display refresh rate.
            let wasRunning = frameSampler.isRunning
            let maximumFPS = chrome.diagnosticsWindow?.windowScene?.screen.maximumFramesPerSecond ?? 60
            frameSampler.record(timestamp: now, maximumFramesPerSecond: maximumFPS)
            if !wasRunning { log("帧采样开始（屏幕最高 \(maximumFPS)Hz）") }
        }
        guard now - lastScrollSampleTime >= 0.1 else { return }
        lastScrollSampleTime = now
        log("滚动 \(chrome.diagnosticsSnapshot().compactLine)")
    }

    func noteScrollPhase(_ phase: String, from chrome: VideoDetailNestedSheetChrome) {
        lastScrollActivityTime = CACurrentMediaTime()
        log("\(phase) \(chrome.diagnosticsSnapshot().compactLine)")
    }

    func recordEdgeState(scrollView: UIScrollView, edge: VideoDetailEdgeDiagEdge, container: UIView?, reason: String) {
        let effect = edge == .top ? scrollView.topEdgeEffect : scrollView.bottomEdgeEffect
        let state = "\(Self.describe(effect.style))·\(effect.isHidden ? "隐藏" : "显示")·\(Self.describeContainer(container))"
        let key = "\(ObjectIdentifier(scrollView))|\(edge.rawValue)"
        let previous = lastEdgeStates[key]
        guard previous != state else { return }
        lastEdgeStates[key] = state
        edgeChangesInWindow += 1
        log("边缘 [\(owner(of: scrollView))] \(edge.rawValue)：\(previous ?? "初始") → \(state)（\(reason)）")
    }

    func noteSheetFrameUpdate(_ frame: CGRect, displayScale: CGFloat, from chrome: VideoDetailNestedSheetChrome) {
        sheetUpdatesInWindow += 1
        let scale = displayScale > 0 ? displayScale : 3
        let values = [frame.minX, frame.minY, frame.width, frame.height]
        guard values.contains(where: { abs($0 * scale - ($0 * scale).rounded()) > 0.01 }) else { return }
        misalignedInWindow += 1
        let now = CACurrentMediaTime()
        guard now - lastMisalignedLogTime >= 0.5 else { return }
        lastMisalignedLogTime = now
        log("sheet 非像素对齐 [\(chrome.diagnosticsTabTitle)] frame=\(Self.format(frame)) scale=\(Self.format(scale))")
    }

    func log(_ message: String) {
        let elapsed = CACurrentMediaTime() - startTime
        logLines.append(String(format: "%9.3f ", elapsed) + message)
        if logLines.count > maxLogLines + 500 {
            logLines.removeFirst(500)
            droppedLogLines += 500
        }
    }

    func clearLog() {
        logLines.removeAll()
        droppedLogLines = 0
        lastEdgeStates.removeAll()
        log("日志已清空 \(Self.buildDescription)")
    }

    // MARK: Scroll view scan

    func scanScrollViews() {
        guard let scene = chromes.allObjects.compactMap({ $0.diagnosticsWindow?.windowScene }).first else {
            log("扫描：没有找到视频页窗口")
            return
        }
        var lines: [String] = []
        var counts = (total: 0, top: 0, bottom: 0)
        for window in scene.windows where !(window is VideoDetailEdgeDiagOverlayWindow) && !window.isHidden {
            collectScrollViews(in: window, window: window, lines: &lines, counts: &counts)
        }
        let activeChrome = chromes.allObjects.first { $0.isDiagnosticsActiveTab } ?? chromes.allObjects.first
        if let navigation = activeChrome?.diagnosticsNavigationController {
            if let top = navigation.topViewController {
                lines.append(
                    "导航 contentScrollView 顶=\(Self.describeScrollView(top.contentScrollView(for: .top))) "
                        + "底=\(Self.describeScrollView(top.contentScrollView(for: .bottom)))")
            }
            lines.append(
                "导航 导航栏隐藏=\(navigation.isNavigationBarHidden) 工具栏隐藏=\(navigation.isToolbarHidden) "
                    + "工具栏外观=\(Self.describe(navigation.toolbar.traitCollection.userInterfaceStyle))")
        }
        lastScanSummary = "上屏\(counts.total) 贴顶可见\(counts.top) 贴底可见\(counts.bottom)"
        log("扫描开始 ------")
        for line in lines { log(line) }
        log("扫描结束 \(lastScanSummary)")
        tick()
    }

    private func collectScrollViews(
        in view: UIView, window: UIWindow, lines: inout [String], counts: inout (total: Int, top: Int, bottom: Int)
    ) {
        guard !view.isHidden, view.alpha > 0.01 else { return }
        if let scrollView = view as? UIScrollView {
            let frame = scrollView.convert(scrollView.bounds, to: window)
            if frame.intersects(window.bounds), frame.width > 1, frame.height > 1 {
                counts.total += 1
                let top = scrollView.topEdgeEffect
                let bottom = scrollView.bottomEdgeEffect
                let touchesTop = frame.minY <= window.safeAreaInsets.top + 64
                let touchesBottom = frame.maxY >= window.bounds.height - window.safeAreaInsets.bottom - 64
                if touchesTop, !top.isHidden { counts.top += 1 }
                if touchesBottom, !bottom.isHidden { counts.bottom += 1 }
                lines.append(
                    "· \(type(of: scrollView)) [\(owner(of: scrollView))] frame=\(Self.format(frame)) "
                        + "offset=\(Self.format(scrollView.contentOffset.y)) "
                        + "顶=\(Self.describe(top.style))/\(top.isHidden ? "隐" : "显")\(touchesTop ? "/贴边" : "") "
                        + "底=\(Self.describe(bottom.style))/\(bottom.isHidden ? "隐" : "显")\(touchesBottom ? "/贴边" : "") "
                        + "外观=\(Self.describe(scrollView.traitCollection.userInterfaceStyle))")
            }
        }
        for subview in view.subviews {
            collectScrollViews(in: subview, window: window, lines: &lines, counts: &counts)
        }
    }

    // MARK: Export

    func exportText() -> String {
        var lines = [
            "cilicili Issue #79 诊断日志",
            "生成时间 \(ISO8601DateFormatter().string(from: Date()))",
            Self.buildDescription,
            deviceDescription(),
            "当前方案 \(VideoDetailEdgeDiagPreset.name(for: options)) \(options.summary)",
            "扫描 \(lastScanSummary)",
        ]
        if droppedLogLines > 0 { lines.append("（较早的 \(droppedLogLines) 行已丢弃）") }
        lines.append("------ 事件 ------")
        lines.append(contentsOf: logLines)
        if let lastHUDText {
            lines.append("------ 最近状态 ------")
            lines.append(lastHUDText)
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Periodic refresh

    private func startTickIfNeeded() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 0.25, repeats: true) { _ in
            MainActor.assumeIsolated { VideoDetailEdgeEffectDiagnostics.shared.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    func tick() {
        rollCountersIfNeeded()
        let live = chromes.allObjects
        guard !live.isEmpty else {
            overlay.hide(force: true)
            stopFrameSampling(reason: "离开视频页")
            restoreToolbarAppearance()
            tickTimer?.invalidate()
            tickTimer = nil
            return
        }
        if options.hostAppearance == .followToolbar {
            for chrome in live { chrome.reapplyDiagnosticsHostAppearance() }
        }
        syncToolbarAppearance(for: live)
        if frameSampler.isRunning, CACurrentMediaTime() - lastScrollActivityTime > 0.6 {
            stopFrameSampling(reason: "滚动静止")
        }
        let statusText = makeHUDText(for: live)
        lastHUDText = statusText
        guard !Self.isRunningTests,
            let scene = live.first(where: { $0.isDiagnosticsOnScreen })?.diagnosticsWindow?.windowScene,
            !scene.effectiveGeometry.interfaceOrientation.isLandscape
        else {
            overlay.hide(force: false)
            return
        }
        overlay.show(in: scene)
        overlay.updateHUD(text: showsHUD ? statusText : nil)
    }

    private func stopFrameSampling(reason: String) {
        guard frameSampler.isRunning else { return }
        lastFrameSummary = frameSampler.summary
        frameSampler.stop()
        log("帧采样结束（\(reason)）\(lastFrameSummary)")
    }

    private func rollCountersIfNeeded() {
        let now = CACurrentMediaTime()
        let elapsed = now - counterWindowStart
        guard elapsed >= 1 else { return }
        edgeChangesPerSecond = Int((Double(edgeChangesInWindow) / elapsed).rounded())
        sheetUpdatesPerSecond = Int((Double(sheetUpdatesInWindow) / elapsed).rounded())
        misalignedPerSecond = Int((Double(misalignedInWindow) / elapsed).rounded())
        edgeChangesInWindow = 0
        sheetUpdatesInWindow = 0
        misalignedInWindow = 0
        counterWindowStart = now
    }

    private func makeHUDText(for live: [VideoDetailNestedSheetChrome]) -> String {
        let snapshots = live.map { $0.diagnosticsSnapshot() }.sorted { $0.isActiveTab && !$1.isActiveTab }
        let active = snapshots.first
        let scene: UIWindowScene? = live.first?.diagnosticsWindow?.windowScene
        let systemStyle = scene.map { Self.describe($0.traitCollection.userInterfaceStyle) } ?? "-"
        let reduceTransparency = Self.flag(UIAccessibility.isReduceTransparencyEnabled)
        var lines = ["#79 诊断版第2轮 \(Self.shortBuild) | 方案 \(VideoDetailEdgeDiagPreset.name(for: options))"]
        if let active {
            var appearanceLine = "外观 系统\(systemStyle) 窗口\(active.windowStyle)(覆盖\(active.windowOverride))"
            appearanceLine += " 工具栏\(active.toolbarStyle)(覆盖\(active.toolbarOverride))"
            appearanceLine += " 宿主\(active.hostStyle) 内容\(active.contentStyle)"
            lines.append(appearanceLine)
        }
        lines.append(
            "窗口强制深色 \(lastStatusBarContrastRequest ? "页面请求" : "未请求") | 降低透明度\(reduceTransparency)")
        if let active {
            let ratioText = String(format: "%.2f", Double(active.collapsedRatio))
            var stateLine = "状态 \(active.isPausedCoverMode ? "暂停" : "播放") 比例\(ratioText)"
            stateLine += " maxTravel \(Self.format(active.maxTravel)) 交互\(active.isDriverInteracting ? "是" : "否")"
            if active.isDriverAnimating { stateLine += " 动画中" }
            lines.append(stateLine)
        }
        for snapshot in snapshots {
            var tabLine = "[\(snapshot.tabTitle)\(snapshot.isActiveTab ? "*" : " ")]"
            tabLine += " 外层\(Self.format(snapshot.outerOffset)) 内层\(Self.format(snapshot.innerVirtualOffset))"
            tabLine += " 宿主\(snapshot.hostStyle)"
            if !snapshot.isOnScreen { tabLine += " 未上屏" }
            lines.append(tabLine)
            var edgeLine = "  顶 \(snapshot.topStyle)·\(snapshot.topHidden ? "隐" : "显")·\(snapshot.topContainer)"
            edgeLine += "  底 \(snapshot.bottomStyle)·\(snapshot.bottomHidden ? "隐" : "显")·\(snapshot.bottomContainer)"
            lines.append(edgeLine)
        }
        lines.append("收起栏 \(active?.collapsedBarState ?? "-") | 图层动画 \(active?.layerAnimationCount ?? 0)")
        lines.append("帧 \(frameSampler.isRunning ? frameSampler.summary : lastFrameSummary)")
        lines.append("每秒 边缘变更\(edgeChangesPerSecond) sheet\(sheetUpdatesPerSecond) 未对齐\(misalignedPerSecond)")
        lines.append("扫描 \(lastScanSummary)")
        return lines.joined(separator: "\n")
    }

    private func owner(of scrollView: UIScrollView) -> String {
        for chrome in chromes.allObjects {
            if chrome.outerScrollView === scrollView { return "\(chrome.diagnosticsTabTitle)外层" }
            if chrome.diagnosticsInnerScrollView === scrollView { return "\(chrome.diagnosticsTabTitle)内层" }
        }
        return "其他"
    }

    private func deviceDescription() -> String {
        let device = UIDevice.current
        let scene = chromes.allObjects.compactMap { $0.diagnosticsWindow?.windowScene }.first
        let maximumFPS = scene?.screen.maximumFramesPerSecond ?? 0
        let systemStyle = scene.map { Self.describe($0.traitCollection.userInterfaceStyle) } ?? "-"
        let parts: [String] = [
            "设备 \(Self.machineIdentifier)",
            "\(device.systemName) \(device.systemVersion)",
            "最高\(maximumFPS)Hz",
            "系统外观\(systemStyle)",
            "降低透明度\(Self.flag(UIAccessibility.isReduceTransparencyEnabled))",
            "减弱动态效果\(Self.flag(UIAccessibility.isReduceMotionEnabled))",
            "增强对比度\(Self.flag(UIAccessibility.isDarkerSystemColorsEnabled))",
            "低电量模式\(Self.flag(ProcessInfo.processInfo.isLowPowerModeEnabled))",
        ]
        return parts.joined(separator: " ")
    }

    // MARK: Formatting helpers

    static var buildDescription: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "版本 \(version) (\(build)) Issue79 诊断版"
    }

    static var shortBuild: String {
        "b" + ((Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "?")
    }

    static var machineIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafeBytes(of: &systemInfo.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    static func flag(_ value: Bool) -> String { value ? "开" : "关" }

    static func format(_ value: CGFloat) -> String { String(format: "%.1f", Double(value)) }

    static func format(_ rect: CGRect) -> String {
        "(\(format(rect.minX)),\(format(rect.minY)),\(format(rect.width)),\(format(rect.height)))"
    }

    static func describe(_ style: UIScrollEdgeEffect.Style) -> String {
        if style == .hard { return "hard" }
        if style == .soft { return "soft" }
        if style == .automatic { return "auto" }
        return "其他"
    }

    static func describe(_ style: UIUserInterfaceStyle) -> String {
        switch style {
        case .light: return "浅"
        case .dark: return "深"
        default: return "未定"
        }
    }

    static func describeContainer(_ view: UIView?) -> String {
        guard let view else { return "无" }
        if view is UIToolbar { return "工具栏" }
        if view is UINavigationBar { return "导航栏" }
        if view is VideoDetailPausedCollapsedBarView { return "收起栏" }
        return String(describing: type(of: view))
    }

    static func describeScrollView(_ scrollView: UIScrollView?) -> String {
        guard let scrollView else { return "nil" }
        return String(describing: type(of: scrollView))
    }
}

/// Passive frame-pacing sampler: it only measures the gaps between scroll callbacks (one per rendered frame while the
/// content offset changes). Unlike a CADisplayLink it never asks the display for a refresh rate, so it cannot change
/// the ProMotion behaviour that is being observed.
@MainActor final class VideoDetailEdgeDiagFrameSampler {
    var onHitch: ((CFTimeInterval, CFTimeInterval) -> Void)?
    private(set) var isRunning = false
    private var lastTimestamp: CFTimeInterval = 0
    private var expectedInterval: CFTimeInterval = 1.0 / 60
    private var sampleCount = 0
    private var hitchCount = 0
    private var intervalSum: CFTimeInterval = 0
    private var maxInterval: CFTimeInterval = 0

    var summary: String {
        let rate = intervalSum > 0 ? Double(sampleCount) / intervalSum : 0
        let longest = String(format: "%.1f", maxInterval * 1000)
        return "滚动回调\(Int(rate.rounded()))次/秒 卡顿\(hitchCount) 最长间隔\(longest)ms 样本\(sampleCount)"
    }

    func record(timestamp: CFTimeInterval, maximumFramesPerSecond: Int) {
        guard isRunning, timestamp - lastTimestamp <= 1.0 else {
            isRunning = true
            lastTimestamp = timestamp
            expectedInterval = 1.0 / Double(max(maximumFramesPerSecond, 1))
            sampleCount = 0
            hitchCount = 0
            intervalSum = 0
            maxInterval = 0
            return
        }
        let interval = timestamp - lastTimestamp
        // Nested inner/outer scroll callbacks can both fire inside the same frame; count that frame once.
        guard interval >= 0.001 else { return }
        lastTimestamp = timestamp
        sampleCount += 1
        intervalSum += interval
        maxInterval = max(maxInterval, interval)
        // Gaps longer than 250 ms are usually a resting finger during a drag rather than a dropped frame.
        if interval > expectedInterval * 2.5, interval <= 0.25 {
            hitchCount += 1
            onHitch?(interval, expectedInterval)
        }
    }

    func stop() {
        isRunning = false
        lastTimestamp = 0
    }
}
