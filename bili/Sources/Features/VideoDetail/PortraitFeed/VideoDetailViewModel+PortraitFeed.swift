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
    /// The detail player's 竖屏 button applies: a regular video, shown as a regular detail page.
    var canEnterPortraitFeedPresentation: Bool {
        !isPortraitFeedPresentationActive && playbackContentMode == .video
            && HomePortraitPlaybackPolicy.isEligible(detail) && !isPlaybackInvalidatedForNavigation
            && !isPlaybackTerminatedForNavigation
    }
    /// A page that came from the portrait player goes back to it. Any other page starts one with its own video
    /// first and its related videos after it; swiping past the last one shows a notice.
    func enterPortraitFeedPresentation() {
        guard canEnterPortraitFeedPresentation else { return }
        if let portraitFeed {
            portraitFeed.resumePresentation(showing: detail)
            return
        }
        let session = PortraitFeedSession(startVideo: detail, candidates: related, source: nil)
        portraitFeed = session
        session.activate(owner: self)
    }
    /// Like button of the portrait player: same toggle as the detail page, with feedback shown as a toast because
    /// the detail page's interaction message is hidden there.
    func togglePortraitFeedLike() {
        guard !isPlaybackInvalidatedForNavigation, !isMutatingLike, !isMutatingInteraction else { return }
        guard sessionStore.isLoggedIn else {
            transientFeedbackToast = VideoDetailTransientToast(message: "登录后才能点赞")
            return
        }
        let bvid = detail.bvid
        Task { @MainActor [weak self] in
            guard let self, self.detail.bvid == bvid else { return }
            let succeeded = await self.toggleLike()
            guard !succeeded, self.detail.bvid == bvid, let message = self.interactionMessage, !message.isEmpty else {
                return
            }
            self.transientFeedbackToast = VideoDetailTransientToast(message: message)
        }
    }
    /// The portrait player's comment button: the video's comments in a sheet over the playing video, the same sheet
    /// dynamic posts use.
    func showPortraitFeedComments() {
        guard !isPlaybackInvalidatedForNavigation, let target = commentTarget else { return }
        portraitFeedCommentsSubject = CommentsSheetSubject(
            id: "video:\(target.oid):\(target.type)", commentOID: target.oid, commentType: target.type,
            replyCount: detail.stat?.reply, ownerMID: detail.owner?.mid, ownerName: detail.owner?.name,
            ownerFace: detail.owner?.face, referer: "https://www.bilibili.com/video/\(detail.bvid)")
    }
    /// Follow badge on the portrait player's avatar. It only follows; unfollowing stays on the detail page.
    func followFromPortraitFeed() {
        guard !isPlaybackInvalidatedForNavigation, !isMutatingFollow, !interactionState.isFollowing else { return }
        guard sessionStore.isLoggedIn else {
            transientFeedbackToast = VideoDetailTransientToast(message: "登录后才能关注")
            return
        }
        let bvid = detail.bvid
        Task { @MainActor [weak self] in
            guard let self, self.detail.bvid == bvid else { return }
            if await self.toggleFollow() {
                Haptics.success()
            } else if self.detail.bvid == bvid, let message = self.interactionMessage, !message.isEmpty {
                self.transientFeedbackToast = VideoDetailTransientToast(message: message)
            }
        }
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
}
