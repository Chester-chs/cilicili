import Foundation
import XCTest

@testable import bili

final class UploaderRelationListTests: XCTestCase {
    private let samplePayload = """
        {"code":0,"message":"0","ttl":1,"data":{"list":[
          {"mid":946974,"attribute":2,"mtime":1765000000,"tag":null,"special":0,"uname":"影视飓风","face":"//i1.hdslb.com/bfs/face/a.jpg","sign":"更好的画质","official_verify":{"type":0,"desc":"bilibili 知名UP主"},"vip":{"vipType":2}},
          {"mid":"23215368","mtime":0,"uname":"  老番茄 ","face":"https://i0.hdslb.com/bfs/face/b.jpg","sign":"","official_verify":{"type":-1,"desc":""}},
          {"mid":0,"uname":"bogus"}
        ],"re_version":0,"total":399}}
        """
    func testRelationPageDecodesUsersAndSkipsEntriesWithoutMID() throws {
        let response = try JSONDecoder().decode(BiliResponse<UploaderRelationPage>.self, from: Data(samplePayload.utf8))
        let page = try XCTUnwrap(response.payload)
        XCTAssertEqual(page.total, 399)
        XCTAssertEqual(page.list.map(\.mid), [946974, 23215368])
        let first = page.list[0]
        XCTAssertEqual(first.name, "影视飓风")
        XCTAssertEqual(first.face, "https://i1.hdslb.com/bfs/face/a.jpg")
        XCTAssertEqual(first.sign, "更好的画质")
        XCTAssertEqual(first.officialTitle, "bilibili 知名UP主")
        XCTAssertEqual(first.subtitle, "bilibili 知名UP主", "the official verification wins over the signature")
        XCTAssertEqual(first.relatedAt, Date(timeIntervalSince1970: 1_765_000_000))
        XCTAssertEqual(first.owner, VideoOwner(mid: 946974, name: "影视飓风", face: "https://i1.hdslb.com/bfs/face/a.jpg"))
        let second = page.list[1]
        XCTAssertEqual(second.name, "老番茄", "the name is trimmed")
        XCTAssertNil(second.sign)
        XCTAssertNil(second.officialTitle, "type -1 means not verified")
        XCTAssertNil(second.subtitle)
        XCTAssertNil(second.relatedAt)
    }
    func testRelationPageToleratesMissingListAndTotal() throws {
        let response = try JSONDecoder().decode(
            BiliResponse<UploaderRelationPage>.self, from: Data(#"{"code":0,"message":"0","data":{}}"#.utf8))
        let page = try XCTUnwrap(response.payload)
        XCTAssertTrue(page.list.isEmpty)
        XCTAssertNil(page.total)
    }
    func testHasMoreFollowsTotalWhenKnownAndPageSizeOtherwise() {
        XCTAssertTrue(UploaderRelationListPolicy.hasMore(loadedCount: 50, pageItemCount: 50, total: 399))
        XCTAssertFalse(UploaderRelationListPolicy.hasMore(loadedCount: 399, pageItemCount: 49, total: 399))
        XCTAssertFalse(UploaderRelationListPolicy.hasMore(loadedCount: 12, pageItemCount: 12, total: 12))
        XCTAssertTrue(UploaderRelationListPolicy.hasMore(loadedCount: 50, pageItemCount: 50, total: nil))
        XCTAssertFalse(UploaderRelationListPolicy.hasMore(loadedCount: 30, pageItemCount: 30, total: nil))
        XCTAssertFalse(UploaderRelationListPolicy.hasMore(loadedCount: 50, pageItemCount: 0, total: 399))
        XCTAssertTrue(UploaderRelationListPolicy.hasMore(loadedCount: 50, pageItemCount: 50, total: 0), "total 0 is unknown")
    }
    func testCountHeaderPrefersServerTotal() {
        XCTAssertEqual(UploaderRelationListPolicy.countHeader(total: 399, loadedCount: 50), "共 399 人")
        XCTAssertEqual(UploaderRelationListPolicy.countHeader(total: nil, loadedCount: 12), "共 12 人")
        XCTAssertEqual(UploaderRelationListPolicy.countHeader(total: 0, loadedCount: 12), "共 12 人")
        XCTAssertNil(UploaderRelationListPolicy.countHeader(total: nil, loadedCount: 0))
    }
    func testRelationListKindsMapToTheBilibiliRelationEndpoints() {
        XCTAssertEqual(UploaderRelationListKind.followings.title, "关注")
        XCTAssertEqual(UploaderRelationListKind.followers.title, "粉丝")
        XCTAssertEqual(UploaderRelationListKind.followings.apiPath, "/x/relation/followings")
        XCTAssertEqual(UploaderRelationListKind.followers.apiPath, "/x/relation/fans")
        XCTAssertEqual(UploaderRelationListPolicy.pageSize, 50)
    }
    @MainActor func testLandscapeDoubleTapSeekStepPersistsAndDefaultsToTenSeconds() {
        let suite = "cc.bili.tests.doubleTapSeek.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LibraryStore(userDefaults: defaults)
        XCTAssertEqual(store.playerLandscapeDoubleTapSeekStep, .tenSeconds)
        store.setPlayerLandscapeDoubleTapSeekStep(.fiveSeconds)
        XCTAssertEqual(store.playerLandscapeDoubleTapSeekStep, .fiveSeconds)
        XCTAssertEqual(defaults.string(forKey: "cc.bili.player.landscapeDoubleTapSeekStep.v1"), "5")
        let reloaded = LibraryStore(userDefaults: defaults)
        XCTAssertEqual(reloaded.playerLandscapeDoubleTapSeekStep, .fiveSeconds)
    }
}
