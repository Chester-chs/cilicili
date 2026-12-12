import Combine
import SwiftUI
import UIKit

nonisolated enum PortraitFeedChromePolicy {
    /// Square and near-square sources keep the collapse button: rotating them would not enlarge the picture.
    static let landscapeAspectRatioThreshold: CGFloat = 1.05
    static let rotateSymbolName = "rectangle.portrait.rotate"
}

/// Top-leading button of the portrait player for landscape sources: collapses to the regular detail page.
struct PortraitFeedCollapseButton: View {
    @Environment(\.playerNativeControlMetrics) private var metrics
    let action: () -> Void
    var body: some View {
        PlayerNativeGlassIconButton(
            systemName: "chevron.down", accessibilityLabel: "收起到视频详情",
            accessibilityIdentifier: "ui.player.portraitFeed.collapse", metrics: metrics, action: action)
    }
}

/// Like button of the portrait player's control row; behaves like the detail page's like button.
struct PortraitFeedLikeButton: View {
    @Environment(\.playerNativeControlMetrics) private var metrics
    @Environment(\.appThemeTintColor) private var appTintColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var store: VideoDetailInteractionRenderStore
    let action: () -> Void
    var body: some View {
        let isLiked = store.interactionState.isLiked
        let icon = Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
            .font(.system(size: metrics.iconSize, weight: .semibold))
            .frame(width: metrics.controlHeight, height: metrics.controlHeight)
        Button {
            Haptics.light()
            action()
        } label: {
            if isLiked {
                if reduceMotion {
                    icon.foregroundStyle(appTintColor)
                } else {
                    icon.foregroundStyle(appTintColor).contentTransition(.symbolEffect(.replace))
                }
            } else if reduceMotion {
                icon
            } else {
                icon.contentTransition(.symbolEffect(.replace))
            }
        }.disabled(store.isMutatingLike).biliPlayerCompactGlassCircle(metrics: metrics)
            .accessibilityLabel(isLiked ? "取消点赞" : "点赞").accessibilityIdentifier("ui.player.portraitFeed.like")
    }
}

/// Shown while the detail page is being built, so a portrait-player route never flashes the detail skeleton.
struct PortraitFeedInitialContent: View {
    let video: VideoItem
    var body: some View {
        ZStack {
            Color.black
            CachedRemoteImage(
                url: video.portraitFeedCoverURL, targetPixelSize: PortraitFeedCoverImage.targetPixelSize,
                animatesAppearance: false
            ) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Color.black
            }
            NativeLoadingIndicator().tint(.white)
        }.ignoresSafeArea().accessibilityElement(children: .ignore).accessibilityLabel("正在打开视频")
    }
}

/// Views the player surface host uses for the paging transition: the neighbor's cover that slides in, and the
/// same cover kept over the player until the switched video draws its first frame.
@MainActor final class PortraitFeedSurfacePagingViews {
    let neighborImageView = UIImageView()
    let placeholderImageView = UIImageView()
    private(set) var direction: PortraitFeedDirection?
    private var neighborBVID: String?
    private var placeholderBVID: String?
    private var images: [String: UIImage] = [:]
    private var imageOrder: [String] = []
    private var loadTasks: [String: Task<Void, Never>] = [:]
    private var firstFrameCancellable: AnyCancellable?
    private static let imageCapacity = 6
    init() {
        for view in [neighborImageView, placeholderImageView] {
            view.backgroundColor = .black
            view.contentMode = .scaleAspectFit
            view.clipsToBounds = true
            view.isUserInteractionEnabled = false
            view.accessibilityElementsHidden = true
            view.isHidden = true
        }
    }
    func prepareImages(for videos: [VideoItem]) {
        videos.forEach(requestImage(for:))
    }
    func showNeighbor(_ video: VideoItem?, direction: PortraitFeedDirection?) {
        self.direction = direction
        guard let video, direction != nil else {
            hideNeighbor()
            return
        }
        neighborImageView.isHidden = false
        guard neighborBVID != video.bvid else { return }
        neighborBVID = video.bvid
        neighborImageView.image = images[video.bvid]
        requestImage(for: video)
    }
    func hideNeighbor() {
        neighborBVID = nil
        direction = nil
        neighborImageView.isHidden = true
        neighborImageView.image = nil
    }
    func showPlaceholder(for video: VideoItem) {
        firstFrameCancellable = nil
        placeholderBVID = video.bvid
        placeholderImageView.layer.removeAllAnimations()
        placeholderImageView.image = images[video.bvid]
        placeholderImageView.alpha = 1
        placeholderImageView.isHidden = false
        requestImage(for: video)
    }
    func hidePlaceholder(animated: Bool) {
        firstFrameCancellable = nil
        placeholderBVID = nil
        guard !placeholderImageView.isHidden else { return }
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            placeholderImageView.isHidden = true
            placeholderImageView.image = nil
            return
        }
        UIView.animate(withDuration: 0.22, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.placeholderImageView.alpha = 0
        } completion: { [weak self] _ in
            guard let self, self.placeholderBVID == nil else { return }
            self.placeholderImageView.isHidden = true
            self.placeholderImageView.image = nil
            self.placeholderImageView.alpha = 1
        }
    }
    /// Keeps the cover until the next player presents its first frame; a paused or failed start keeps it.
    func hidePlaceholderOnFirstFrame(of players: AnyPublisher<PlayerStateViewModel?, Never>) {
        firstFrameCancellable = players
            .compactMap { $0 }
            .map { player in player.$hasPresentedPlayback.filter { $0 }.map { _ in () }.eraseToAnyPublisher() }
            .switchToLatest()
            .first()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.hidePlaceholder(animated: true) }
    }
    func tearDown() {
        loadTasks.values.forEach { $0.cancel() }
        loadTasks.removeAll()
        firstFrameCancellable = nil
        images.removeAll()
        imageOrder.removeAll()
        hideNeighbor()
        placeholderImageView.isHidden = true
        placeholderImageView.image = nil
    }
    private func requestImage(for video: VideoItem) {
        let bvid = video.bvid
        guard images[bvid] == nil, loadTasks[bvid] == nil, let url = video.portraitFeedCoverURL else { return }
        loadTasks[bvid] = Task { [weak self] in
            let image = await RemoteImageCache.shared.load(
                url: url, scale: 1, targetPixelSize: PortraitFeedCoverImage.targetPixelSize)
            guard let self, !Task.isCancelled else { return }
            self.loadTasks[bvid] = nil
            guard let image else { return }
            self.store(image, for: bvid)
            if self.neighborBVID == bvid { self.neighborImageView.image = image }
            if self.placeholderBVID == bvid { self.placeholderImageView.image = image }
        }
    }
    private func store(_ image: UIImage, for bvid: String) {
        images[bvid] = image
        imageOrder.removeAll { $0 == bvid }
        imageOrder.append(bvid)
        while imageOrder.count > Self.imageCapacity {
            let evicted = imageOrder.removeFirst()
            if evicted != neighborBVID, evicted != placeholderBVID { images[evicted] = nil }
        }
    }
}
