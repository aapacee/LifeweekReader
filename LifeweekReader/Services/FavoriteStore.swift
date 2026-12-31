import Foundation
import Observation

/// 收藏期刊存储：全量快照持久化到 UserDefaults，
/// 即使被收藏期不在当前已加载列表里（如 1995–2024 联网检索到的期），离线也能完整展示封面与目录。
/// 状态只在主线程（SwiftUI 视图）读写，因此标记 @unchecked Sendable 以满足 Swift 6 严格并发。
@Observable
final class FavoriteStore: @unchecked Sendable {
    static let shared = FavoriteStore()

    /// 已收藏期刊（按期号倒序：新收藏的在前）
    private(set) var favorites: [MagazineIssue] = []

    @ObservationIgnored private let key = "lifeweek.favorite.issues.v1"
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([MagazineIssue].self, from: data) {
            favorites = Self.sorted(decoded)
        }
    }

    func isFavorite(_ issueID: String) -> Bool {
        favorites.contains(where: { $0.id == issueID })
    }

    /// 收藏 / 取消收藏
    func toggle(_ issue: MagazineIssue) {
        if isFavorite(issue.id) {
            favorites.removeAll(where: { $0.id == issue.id })
        } else {
            favorites.append(issue)
            favorites = Self.sorted(favorites)
        }
        save()
    }

    func remove(_ issueID: String) {
        favorites.removeAll(where: { $0.id == issueID })
        save()
    }

    private static func sorted(_ items: [MagazineIssue]) -> [MagazineIssue] {
        items.sorted { ($0.sortYear, $0.sortIssue) > ($1.sortYear, $1.sortIssue) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(favorites) else { return }
        defaults.set(data, forKey: key)
    }
}
