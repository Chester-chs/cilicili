import CoreGraphics
import XCTest

@testable import bili

final class PlayerDoubleTapGesturePolicyTests: XCTestCase {
    func testAcceptsEntireVideoSurfaceForPlaybackToggle() {
        XCTAssertTrue(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 0, width: 400))
        XCTAssertTrue(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 100, width: 400))
        XCTAssertTrue(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 399, width: 400))
        XCTAssertTrue(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 400, width: 400))
    }
    func testIgnoresTapOutsideVideoSurface() {
        XCTAssertFalse(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: -1, width: 400))
        XCTAssertFalse(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 401, width: 400))
    }
    func testIgnoresTapWithoutUsableWidth() {
        XCTAssertFalse(PlayerDoubleTapGesturePolicy.shouldTogglePlayback(locationX: 10, width: 0))
    }
    func testLandscapeFullscreenOuterQuartersSeekAndMiddleHalfTogglesPlayback() {
        let width: CGFloat = 852
        let quarter = width * PlayerDoubleTapGesturePolicy.edgeSeekZoneFraction
        XCTAssertEqual(PlayerDoubleTapGesturePolicy.action(locationX: 0, width: width, allowsEdgeSeek: true), .seekBackward)
        XCTAssertEqual(
            PlayerDoubleTapGesturePolicy.action(locationX: quarter - 1, width: width, allowsEdgeSeek: true), .seekBackward)
        XCTAssertEqual(
            PlayerDoubleTapGesturePolicy.action(locationX: quarter, width: width, allowsEdgeSeek: true), .togglePlayback)
        XCTAssertEqual(
            PlayerDoubleTapGesturePolicy.action(locationX: width / 2, width: width, allowsEdgeSeek: true), .togglePlayback)
        XCTAssertEqual(
            PlayerDoubleTapGesturePolicy.action(locationX: width - quarter, width: width, allowsEdgeSeek: true),
            .togglePlayback)
        XCTAssertEqual(
            PlayerDoubleTapGesturePolicy.action(locationX: width - quarter + 1, width: width, allowsEdgeSeek: true),
            .seekForward)
        XCTAssertEqual(PlayerDoubleTapGesturePolicy.action(locationX: width, width: width, allowsEdgeSeek: true), .seekForward)
        XCTAssertNil(PlayerDoubleTapGesturePolicy.action(locationX: -1, width: width, allowsEdgeSeek: true))
        XCTAssertNil(PlayerDoubleTapGesturePolicy.action(locationX: width + 1, width: width, allowsEdgeSeek: true))
    }
    func testEdgeSeekDisabledKeepsWholeSurfaceAsPlaybackToggle() {
        XCTAssertEqual(PlayerDoubleTapGesturePolicy.action(locationX: 0, width: 852, allowsEdgeSeek: false), .togglePlayback)
        XCTAssertEqual(PlayerDoubleTapGesturePolicy.action(locationX: 852, width: 852, allowsEdgeSeek: false), .togglePlayback)
        XCTAssertNil(PlayerDoubleTapGesturePolicy.action(locationX: 10, width: 0, allowsEdgeSeek: false))
    }
    func testEdgeSeekRequiresLandscapeFullscreenAndSeekableStream() {
        let landscape = CGSize(width: 852, height: 393)
        let portraitFullscreen = CGSize(width: 393, height: 852)
        XCTAssertTrue(
            PlayerDoubleTapGesturePolicy.allowsEdgeSeek(isFullscreenActive: true, surfaceSize: landscape, canSeek: true))
        XCTAssertFalse(
            PlayerDoubleTapGesturePolicy.allowsEdgeSeek(isFullscreenActive: false, surfaceSize: landscape, canSeek: true),
            "the embedded 16:9 player keeps double tap as play/pause")
        XCTAssertFalse(
            PlayerDoubleTapGesturePolicy.allowsEdgeSeek(
                isFullscreenActive: true, surfaceSize: portraitFullscreen, canSeek: true),
            "the portrait fullscreen keeps double tap as play/pause")
        XCTAssertFalse(
            PlayerDoubleTapGesturePolicy.allowsEdgeSeek(isFullscreenActive: true, surfaceSize: landscape, canSeek: false),
            "a live stream never seeks")
        XCTAssertFalse(
            PlayerDoubleTapGesturePolicy.allowsEdgeSeek(isFullscreenActive: true, surfaceSize: .zero, canSeek: true))
    }
    func testSeekStepOptionsAreFiveAndTenSecondsWithMatchingSymbols() {
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.allCases, [.fiveSeconds, .tenSeconds])
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.fiveSeconds.seconds, 5)
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.tenSeconds.seconds, 10)
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.fiveSeconds.title, "5 秒")
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.tenSeconds.title, "10 秒")
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.tenSeconds.systemImage(forward: true), "goforward.10")
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep.fiveSeconds.systemImage(forward: false), "gobackward.5")
        XCTAssertEqual(PlayerLandscapeDoubleTapSeekStep(rawValue: "10"), .tenSeconds)
    }
    func testSeekFeedbackAccumulatesSameDirectionAndRestartsOnDirectionChange() {
        let first = PlayerDoubleTapSeekFeedback.next(after: nil, delta: 10)
        XCTAssertTrue(first.isForward)
        XCTAssertEqual(first.accumulatedSeconds, 10)
        XCTAssertEqual(first.title, "快进 10 秒")
        XCTAssertEqual(first.systemImage, "goforward.10")
        let second = PlayerDoubleTapSeekFeedback.next(after: first, delta: 10)
        XCTAssertEqual(second.accumulatedSeconds, 20)
        XCTAssertEqual(second.title, "快进 20 秒")
        XCTAssertEqual(second.systemImage, "goforward", "20 has no numbered SF Symbol")
        let third = PlayerDoubleTapSeekFeedback.next(after: second, delta: 10)
        XCTAssertEqual(third.systemImage, "goforward.30")
        let back = PlayerDoubleTapSeekFeedback.next(after: third, delta: -5)
        XCTAssertFalse(back.isForward)
        XCTAssertEqual(back.accumulatedSeconds, 5)
        XCTAssertEqual(back.title, "快退 5 秒")
        XCTAssertEqual(back.systemImage, "gobackward.5")
    }
}
