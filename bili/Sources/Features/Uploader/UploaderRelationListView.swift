import Combine
import SwiftUI

/// Which relation list the own space opens from its stat row: 关注 or 粉丝.
nonisolated enum UploaderRelationListKind: String, Hashable, CaseIterable, Sendable {
    case followings, followers
    var title: String { self == .followings ? "关注" : "粉丝" }
    var emptyTitle: String { self == .followings ? "还没有关注任何人" : "还没有粉丝" }
    var emptySystemImage: String { self == .followings ? "person.badge.plus" : "person.2" }
    var apiPath: String { self == .followings ? "/x/relation/followings" : "/x/relation/fans" }
}

struct UploaderRelationListRoute: Hashable {
    let owner: VideoOwner
    let kind: UploaderRelationListKind
}

/// One entry of `/x/relation/followings` or `/x/relation/fans`.
nonisolated struct UploaderRelationUser: Identifiable, Hashable, Sendable, Decodable {
    let mid: Int
    let name: String
    let face: String?
    let sign: String?
    let officialTitle: String?
    let relatedAt: Date?
    var id: Int { mid }
    var owner: VideoOwner { VideoOwner(mid: mid, name: name, face: face) }
    /// The one-line description under the name: the official verification first, otherwise the signature.
    var subtitle: String? { officialTitle ?? sign }
    init(mid: Int, name: String, face: String?, sign: String?, officialTitle: String? = nil, relatedAt: Date? = nil) {
        self.mid = mid
        self.name = name
        self.face = face
        self.sign = sign
        self.officialTitle = officialTitle
        self.relatedAt = relatedAt
    }
    private enum CodingKeys: String, CodingKey { case mid, uname, name, face, sign, mtime, officialVerify = "official_verify" }
    private enum OfficialKeys: String, CodingKey { case type, desc }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mid = c.lossyInt(.mid) ?? 0
        name = c.lossyStr(.uname, .name)?.trimmedNil ?? "用户"
        face = c.lossyStr(.face)?.trimmedNil?.normalizedBiliURL()
        sign = c.lossyStr(.sign)?.trimmedNil
        if let official = try? c.nestedContainer(keyedBy: OfficialKeys.self, forKey: .officialVerify),
            (official.lossyInt(.type) ?? -1) >= 0 {
            officialTitle = official.lossyStr(.desc)?.trimmedNil
        } else { officialTitle = nil }
        relatedAt = c.lossyInt(.mtime).flatMap { $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil }
    }
}

nonisolated struct UploaderRelationPage: Decodable, Sendable {
    let list: [UploaderRelationUser]
    let total: Int?
    private enum CodingKeys: CodingKey { case list, total }
    init(list: [UploaderRelationUser], total: Int?) {
        self.list = list
        self.total = total
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        list = (try c.decodeIfPresent([UploaderRelationUser].self, forKey: .list) ?? []).filter { $0.mid > 0 }
        total = c.decodeLossyIntIfPresent(forKey: .total)
    }
}

nonisolated enum UploaderRelationListPolicy {
    static let pageSize = 50
    /// Bilibili pages both lists by `pn`; the page after the last one comes back empty, and `total` can be absent.
    static func hasMore(loadedCount: Int, pageItemCount: Int, pageSize: Int = pageSize, total: Int?) -> Bool {
        guard pageItemCount > 0 else { return false }
        if let total, total > 0 { return loadedCount < total }
        return pageItemCount >= pageSize
    }
    static func countHeader(total: Int?, loadedCount: Int) -> String? {
        if let total, total > 0 { return "共 \(total) 人" }
        return loadedCount > 0 ? "共 \(loadedCount) 人" : nil
    }
}

extension BiliAPIClient {
    /// The 关注 or 粉丝 list of `mid`. Both endpoints need the login cookie; the server limits other users' lists.
    func fetchRelationList(kind: UploaderRelationListKind, mid: Int, page: Int) async throws -> UploaderRelationPage {
        let snapshot = requestSnapshot()
        guard snapshot.isLoggedIn else { throw BiliAPIError.missingSESSDATA }
        guard mid > 0 else { throw BiliAPIError.api(code: -400, message: "用户 UID 无效") }
        return try await getPayload(
            path: kind.apiPath, query: [
                "vmid": String(mid), "pn": String(max(1, page)), "ps": String(UploaderRelationListPolicy.pageSize),
                "order": "desc", "order_type": "attention", "web_location": "333.999",
            ], referer: "https://space.bilibili.com/\(mid)", cookieHeader: snapshot.cookieHeader,
            cachePolicy: .reloadIgnoringLocalCacheData)
    }
}

@MainActor final class UploaderRelationListViewModel: ObservableObject {
    @Published private(set) var users: [UploaderRelationUser] = []
    @Published private(set) var state: LoadingState = .idle
    @Published private(set) var loadMoreState: LoadingState = .idle
    @Published private(set) var total: Int?
    @Published private(set) var hasMore = true
    let owner: VideoOwner
    let kind: UploaderRelationListKind
    private let api: BiliAPIClient
    private var nextPage = 1
    private var requestID = UUID()
    init(owner: VideoOwner, kind: UploaderRelationListKind, api: BiliAPIClient) {
        self.owner = owner
        self.kind = kind
        self.api = api
    }
    var countHeader: String? { UploaderRelationListPolicy.countHeader(total: total, loadedCount: users.count) }
    func refresh() async {
        guard !state.isLoading else { return }
        let id = UUID()
        requestID = id
        state = .loading
        loadMoreState = .idle
        do {
            let page = try await api.fetchRelationList(kind: kind, mid: owner.mid, page: 1)
            guard requestID == id, !Task.isCancelled else { return }
            users = page.list
            total = page.total
            nextPage = 2
            hasMore = UploaderRelationListPolicy.hasMore(
                loadedCount: users.count, pageItemCount: page.list.count, total: page.total)
            state = .loaded
        } catch is CancellationError { return } catch {
            guard requestID == id else { return }
            state = .failed(error.localizedDescription)
        }
    }
    func loadMore() async {
        guard hasMore, state == .loaded, !loadMoreState.isLoading else { return }
        let id = requestID
        let page = nextPage
        loadMoreState = .loading
        do {
            let result = try await api.fetchRelationList(kind: kind, mid: owner.mid, page: page)
            guard requestID == id, !Task.isCancelled else { return }
            var seen = Set(users.map(\.mid))
            users += result.list.filter { seen.insert($0.mid).inserted }
            if let total = result.total { self.total = total }
            nextPage = page + 1
            hasMore = UploaderRelationListPolicy.hasMore(
                loadedCount: users.count, pageItemCount: result.list.count, total: result.total ?? total)
            loadMoreState = .idle
        } catch is CancellationError { return } catch {
            guard requestID == id else { return }
            loadMoreState = .failed(error.localizedDescription)
        }
    }
    func loadMoreIfNeeded(current user: UploaderRelationUser) async {
        guard user.id == users.last?.id, loadMoreState == .idle else { return }
        await loadMore()
    }
}

struct UploaderRelationListPage: View {
    @EnvironmentObject private var dependencies: AppDependencies
    @EnvironmentObject private var sessionStore: SessionStore
    let owner: VideoOwner
    let kind: UploaderRelationListKind
    var body: some View {
        let _ = sessionStore.accountConfigurationVersion
        UploaderRelationListContent(owner: owner, kind: kind, api: dependencies.api).id(
            UploaderSpaceRequestIdentity(dependencies.api.requestSnapshot()))
    }
}

private struct UploaderRelationListContent: View {
    @StateObject private var model: UploaderRelationListViewModel
    init(owner: VideoOwner, kind: UploaderRelationListKind, api: BiliAPIClient) {
        _model = StateObject(wrappedValue: UploaderRelationListViewModel(owner: owner, kind: kind, api: api))
    }
    private var kind: UploaderRelationListKind { model.kind }
    var body: some View {
        List {
            if model.users.isEmpty {
                switch model.state {
                case .idle, .loading: Section { LibraryLoadingRow(title: "正在加载\(kind.title)列表") }
                case .failed(let message):
                    Section {
                        LibraryErrorRow(title: "\(kind.title)列表加载失败", message: message) { Task { await model.refresh() } }
                    }
                case .loaded: Section { LibraryEmptyRow(title: kind.emptyTitle, systemImage: kind.emptySystemImage) }
                }
            } else {
                if case .failed(let message) = model.state {
                    Section { LibraryErrorRow(title: "刷新失败", message: message) { Task { await model.refresh() } } }
                }
                Section {
                    ForEach(model.users) { user in
                        UploaderRelationUserRow(user: user).task { await model.loadMoreIfNeeded(current: user) }
                    }
                } header: {
                    if let header = model.countHeader { Text(header) }
                }
                if model.loadMoreState.isLoading {
                    Section { LibraryLoadingRow(title: "正在加载更多") }
                } else if case .failed(let message) = model.loadMoreState {
                    Section { LibraryErrorRow(title: "加载更多失败", message: message) { Task { await model.loadMore() } } }
                } else if !model.hasMore, model.users.count >= UploaderRelationListPolicy.pageSize {
                    Section {
                        Text("没有更多了").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    }
                }
            }
        }.visibleInlineNavigationTitle(kind.title).standardPageHorizontalContentMargins(
            maxContentWidth: AdaptiveLayoutPolicy.readableListMaxWidth
        ).nativeTopScrollEdgeEffect().toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.light()
                    Task { await model.refresh() }
                } label: {
                    if model.state.isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("刷新", systemImage: "arrow.clockwise").labelStyle(.iconOnly)
                    }
                }.disabled(model.state.isLoading || model.loadMoreState.isLoading).tint(.primary)
                    .foregroundStyle(.primary).accessibilityLabel("刷新")
            }
        }.task { if model.state == .idle { await model.refresh() } }.refreshable { await model.refresh() }
            .accessibilityIdentifier("uploader.relation.\(kind.rawValue)")
    }
}

private struct UploaderRelationUserRow: View {
    let user: UploaderRelationUser
    var body: some View {
        VideoOwnerRouteLink(owner: user.owner) {
            HStack(spacing: 12) {
                AvatarRemoteImage(urlString: user.face, pixelSize: 112) {
                    Image(systemName: "person.crop.circle").foregroundStyle(.secondary)
                }.frame(width: 44, height: 44).clipShape(Circle()).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(user.name).appTypography(.author, fallback: .subheadline.weight(.medium)).lineLimit(1)
                    if let subtitle = user.subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }.padding(.vertical, 2).contentShape(Rectangle())
        }.accessibilityElement(children: .combine).accessibilityLabel(
            [user.name, user.subtitle].compactMap { $0 }.joined(separator: "，")
        ).accessibilityHint("打开个人空间")
    }
}
