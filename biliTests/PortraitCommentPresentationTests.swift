import Foundation
import SwiftUI
import UIKit
import XCTest

@testable import bili

final class PortraitCommentPresentationTests: XCTestCase {
    @MainActor func testOnlyEnhancedPortraitCommentsCoverPlayerControls() {
        for enabled in [false, true] {
            for portrait in [false, true] {
                for presented in [false, true] {
                    let hides = PortraitCommentReadability.hidesControls(
                        enabled: enabled, inPortraitFeed: portrait, commentsPresented: presented)
                    XCTAssertEqual(hides, enabled && portrait && presented)
                }
            }
        }
    }

    @MainActor func testReadingDetentsUseEachSheetsInitialHeightAndRespectExpansion() {
        for level in [CommentSheetLevel.primary, .secondary] {
            let policy = CommentSheetPresentationPolicy.detents(
                limitsMaxHeight: true, verticalSizeClass: .regular, sheetLevel: level)
            XCTAssertEqual(PortraitCommentReadability.currentDetent(
                .medium, in: policy.detents, initial: policy.initial), policy.initial)
            XCTAssertEqual(PortraitCommentReadability.currentDetent(
                .large, in: policy.detents, initial: policy.initial), .large)
        }
        let capped = CommentSheetPresentationPolicy.detents(
            limitsMaxHeight: true, verticalSizeClass: .regular, portraitVideoMaxFraction: 0.65)
        XCTAssertEqual(PortraitCommentReadability.currentDetent(
            .large, in: capped.detents, initial: capped.initial), .fraction(0.65))
    }

    @MainActor func testReadingTintRespectsContrastAndTransparencyPreferences() {
        for dark in [false, true] {
            let regular = PortraitCommentReadability.tintOpacity(
                dark: dark, reduceTransparency: false, increasedContrast: false)
            XCTAssertGreaterThanOrEqual(regular, 0.75)
            XCTAssertLessThan(regular, 1)
            XCTAssertEqual(PortraitCommentReadability.tintOpacity(
                dark: dark, reduceTransparency: true, increasedContrast: false), 1)
            XCTAssertEqual(PortraitCommentReadability.tintOpacity(
                dark: dark, reduceTransparency: false, increasedContrast: true), 1)
        }
    }

    @MainActor func testRenderedReadingSurfaceSeparatesTextFromOppositeVideoBrightness() throws {
        // Sample the actual SwiftUI backing over black / white frames without relying on a screenshot of system glass.
        @MainActor func brightness(_ scheme: ColorScheme, enabled: Bool) throws -> Double {
            let layer = ZStack {
                scheme == .light ? Color.black : Color.white
                PortraitCommentReadingBackground()
            }
            .frame(width: 40, height: 100)
            .environment(\.colorScheme, scheme)
            .environment(\.portraitCommentReadingSurface, enabled)
            let image = try XCTUnwrap(ImageRenderer(content: layer).cgImage)
            var pixel = [UInt8](repeating: 0, count: 4)
            try pixel.withUnsafeMutableBytes { bytes in
                let context = try XCTUnwrap(CGContext(
                    data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            return Double(pixel[0]) / 255
        }
        XCTAssertLessThan(try brightness(.light, enabled: false), 0.05)
        XCTAssertGreaterThan(try brightness(.light, enabled: true), 0.60)
        XCTAssertGreaterThan(try brightness(.dark, enabled: false), 0.95)
        XCTAssertLessThan(try brightness(.dark, enabled: true), 0.55)
    }

    @MainActor func testDismissAndVideoSwitchInvalidateSubjectButMetadataRefreshKeepsIt() throws {
        let suite = "PortraitCommentPresentationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let api = BiliAPIClient(
            session: URLSession(configuration: .ephemeral),
            sessionStore: SessionStore(keychain: KeychainStore.inMemory(service: suite)),
            libraryStore: LibraryStore(userDefaults: defaults), homeRecommendDiagnosticsStore: .shared)
        func video(_ bvid: String, aid: Int, title: String = "Video") -> VideoItem {
            VideoItem(
                bvid: bvid, aid: aid, title: title, pic: nil, desc: nil, duration: 60, pubdate: nil,
                owner: nil, stat: nil, cid: 17, pages: nil, dimension: nil)
        }
        let model = VideoDetailViewModel(
            seedVideo: video("BVfirst", aid: 101), api: api, libraryStore: api.libraryStore,
            sessionStore: api.sessionStore, sponsorBlockService: SponsorBlockService())
        let presentation = model.portraitComments
        model.showPortraitFeedComments()
        let first = try XCTUnwrap(presentation.subject)
        XCTAssertEqual(first.commentOID, "101")
        XCTAssertEqual(first.commentType, 1)
        model.detail = video("BVfirst", aid: 101, title: "Updated")
        XCTAssertTrue(presentation.matches(first, target: model.commentTarget))
        presentation.subject = nil
        XCTAssertFalse(presentation.matches(first, target: model.commentTarget))

        model.showPortraitFeedComments()
        model.detail = video("BVsecond", aid: 202)
        XCTAssertNil(presentation.subject)
        XCTAssertFalse(presentation.matches(first, target: model.commentTarget))
        model.showPortraitFeedComments()
        XCTAssertEqual(presentation.subject?.commentOID, "202")
        XCTAssertFalse(presentation.matches(first, target: model.commentTarget))
        model.detail = video("BVsecond", aid: 203)
        XCTAssertNil(presentation.subject)
    }
}
