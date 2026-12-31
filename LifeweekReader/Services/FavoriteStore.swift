import Foundation
import Observation

/// 收藏的期刊条目：在期刊快照之外，记录通过目录长按收藏的那篇文章标题（没有则为 nil）
struct FavoriteIssue: Codable, Hashable, Identifiable, Sendable {
    let issue: MagazineIssue
    /// 通过目录长按收藏文章时记录该文章标题，收藏页卡片会显示「目录：<标题>」
    var articleTitle: String?
    let savedAt: Date

    var id: String { issue.id }
}

/// 收藏期刊存储：全量快照持久化到 UserDefaults，
/// 即使被收藏期不在当前已加载列表里（如 1995–2024 联网检索到的期），离线也能完整展示封面与目录。
/// 状态只在主线程（SwiftUI 视图）读写，因此标记 @unchecked Sendable 以满足 Swift 6 严格并发。
@Observable
final class FavoriteStore: @unchecked Sendable {
    static let shared = FavoriteStore()

    /// 已收藏期刊（按期号倒序：新收藏的在前）
    private(set) var favorites: [FavoriteIssue] = []

    @ObservationIgnored private let key = "lifeweek.favorite.issues.v2"
    @ObservationIgnored private let legacyKey = "lifeweek.favorite.issues.v1"
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([FavoriteIssue].self, from: data) {
            favorites = Self.sorted(decoded)
        } else if let legacy = defaults.data(forKey: legacyKey),
                  let old = try? JSONDecoder().decode([MagazineIssue].self, from: legacy) {
            // 旧版收藏（只存了期刊）自动迁移，保留用户已有收藏
            favorites = Self.sorted(old.map { FavoriteIssue(issue: $0, articleTitle: nil, savedAt: Date()) })
            save()
        }
    }

    func isFavorite(_ issueID: String) -> Bool {
        favorites.contains(where: { $0.id == issueID })
    }

    func favoriteArticleTitle(for issueID: String) -> String? {
        favorites.first(where: { $0.id == issueID })?.articleTitle
    }

    func isArticleFavorited(issue: MagazineIssue, article: ArticleItem) -> Bool {
        favorites.contains(where: { $0.id == issue.id && $0.articleTitle == article.title })
    }

    /// 收藏 / 取消收藏整期（封面长按、详情页红心）
    func toggle(_ issue: MagazineIssue) {
        if isFavorite(issue.id) {
            favorites.removeAll(where: { $0.id == issue.id })
        } else {
            favorites.append(FavoriteIssue(issue: issue, articleTitle: nil, savedAt: Date()))
            favorites = Self.sorted(favorites)
        }
        save()
    }

    /// 目录长按收藏文章：未收藏则收藏该期并记录文章；已收藏同一篇则取消；已收藏该期其他文章则替换为这一篇
    func toggleArticle(issue: MagazineIssue, article: ArticleItem) {
        if let idx = favorites.firstIndex(where: { $0.id == issue.id }) {
            if favorites[idx].articleTitle == article.title {
                favorites.remove(at: idx)
            } else {
                favorites[idx] = FavoriteIssue(issue: issue, articleTitle: article.title, savedAt: Date())
                favorites = Self.sorted(favorites)
            }
        } else {
            favorites.append(FavoriteIssue(issue: issue, articleTitle: article.title, savedAt: Date()))
            favorites = Self.sorted(favorites)
        }
        save()
    }

    func remove(_ issueID: String) {
        favorites.removeAll(where: { $0.id == issueID })
        save()
    }

    private static func sorted(_ items: [FavoriteIssue]) -> [FavoriteIssue] {
        items.sorted { ($0.issue.sortYear, $0.issue.sortIssue) > ($1.issue.sortYear, $1.issue.sortIssue) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(favorites) else { return }
        defaults.set(data, forKey: key)
    }
}
