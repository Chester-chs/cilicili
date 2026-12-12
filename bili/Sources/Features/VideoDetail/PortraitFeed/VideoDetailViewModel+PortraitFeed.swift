import Foundation

/// Portrait player behavior of the detail view model (Issue #78). Swiping reuses the in-place content switch
/// that 合集 episodes use, so the page, its player session, danmaku, history and settings stay the same objects.
extension VideoDetailViewModel {
    var isPortraitFeedPresentationActive: Bool { portraitFeed?.isPresentationActive == true }
    var allowsPortraitFeedPaging: Bool {
        isPortraitFeedPresentationActive && playbackContentMode == .video && !isPlaybackInvalidatedForNavigation
            && !isPlaybackTerminatedForNavigation && stablePlayerViewModel?.isFullscreenScreenLocked != true
    }
    /// Switches the page to `video` without leaving it. Only the current video plays, outputs audio and
    /// reports history; every pending request of the previous video is cancelled or ignored on arrival.
    func switchToPortraitFeedVideo(_ video: VideoItem) {
        guard allowsPortraitFeedPaging, !VideoListenQueueBuilder.representsSameVideo(video, detail) else { return }
        playbackCompletionTask?.cancel()
        playbackCompletionTask = nil
        playbackCompletionTaskToken = nil
        isAwaitingInitialManualPlayback = !libraryStore.videoDetailAutoplayEnabled
        isAwaitingRelatedVideoReturnPlayback = false
        pendingAutomaticPlaybackIntent = nil
        if playbackOptions.recordsPlaybackHistory { libraryStore.recordSessionWatchedVideo(bvid: video.bvid) }
        let targetCID = video.cid ?? video.pages?.first?.cid
        applySwitchedVideoContent(
            video, targetCID: targetCID, didResolveResume: !playbackOptions.resumesPlaybackHistory,
            reloadsInlineContent: false, setsLoadedState: true)
        portraitFeedNeedsInlineContentReload = true
        beginCloudHistoryResumeFetchIfNeeded()
        let switchedBVID = video.bvid
        if let targetCID {
            startPagePlayURLLoadTask { vm, token in
                vm.pageLoadingToken == token && vm.detail.bvid == switchedBVID && vm.selectedCID == targetCID
            }
        }
        Task(priority: .userInitiated) { [weak self] in
            guard let self, self.detail.bvid == switchedBVID else { return }
            await self.refreshDetailMetadata()
            guard targetCID == nil, !self.isPlaybackInvalidatedForNavigation, self.detail.bvid == switchedBVID,
                let resolvedCID = self.selectedCID
            else { return }
            self.startPagePlayURLLoadTask { vm, token in
                vm.pageLoadingToken == token && vm.detail.bvid == switchedBVID && vm.selectedCID == resolvedCID
            }
        }
        PlayerMetricsLog.record(
            .playbackRecovery, metricsID: video.bvid, title: video.title,
            message: "portraitFeed action=switch target=\(video.bvid)")
    }
    /// Collapsing to the regular detail page: paging stops and the inline content skipped while swiping loads.
    func endPortraitFeedPresentation() {
        guard let portraitFeed, portraitFeed.isPresentationActive else { return }
        portraitFeed.endPresentation()
        guard portraitFeedNeedsInlineContentReload, !isPlaybackInvalidatedForNavigation else { return }
        portraitFeedNeedsInlineContentReload = false
        scheduleRelatedLoadIfNeeded()
        beginInitialCommentsLoadIfNeeded(waitForPlaybackStart: false)
    }
    /// Double tap in the portrait player only ever likes; it never removes an existing like.
    func likeFromPortraitFeedGesture() {
        guard !isPlaybackInvalidatedForNavigation, !isMutatingLike, !isMutatingInteraction else { return }
        guard sessionStore.isLoggedIn else {
            transientFeedbackToast = VideoDetailTransientToast(message: "登录后才能点赞")
            return
        }
        guard !interactionState.isLiked else { return }
        let bvid = detail.bvid
        Task { @MainActor [weak self] in
            // `toggleLike` flips the current state, so re-check right before it runs: a late tap must not unlike.
            guard let self, self.detail.bvid == bvid, !self.interactionState.isLiked else { return }
            let succeeded = await self.toggleLike()
            guard !succeeded, self.detail.bvid == bvid, let message = self.interactionMessage, !message.isEmpty else {
                return
            }
            self.transientFeedbackToast = VideoDetailTransientToast(message: message)
        }
    }
}
