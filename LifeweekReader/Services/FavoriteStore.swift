import Foundation
import Observation

/// 收藏的期刊条目：在期刊快照之外，记录通过目录长按收藏的文章标题列表（可多篇）
struct FavoriteIssue: Codable, Hashable, Identifiable, Sendable {
    let issue: MagazineIssue
    /// 通过目录长按收藏的文章标题（可多篇，收藏页卡片逐行显示「目录：<标题>」）
    var articleTitles: [String]
    let savedAt: Date

    var id: String { issue.id }

    init(issue: MagazineIssue, articleTitles: [String], savedAt: Date) {
        self.issue = issue
        self.articleTitles = articleTitles
        self.savedAt = savedAt
    }

    private enum CodingKeys: String, CodingKey {
        case issue, articleTitles, articleTitle, savedAt
    }

    /// 兼容旧版数据：v2.0/v2.1 存的是单个 articleTitle 字段，自动转成数组
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        issue = try c.decode(MagazineIssue.self, forKey: .issue)
        savedAt = try c.decode(Date.self, forKey: .savedAt)
        if let titles = try c.decodeIfPresent([String].self, forKey: .articleTitles) {
            articleTitles = titles
        } else if let single = try c.decodeIfPresent(String.self, forKey: .articleTitle) {
            articleTitles = [single]
        } else {
            articleTitles = []
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(issue, forKey: .issue)
        try c.encode(articleTitles, forKey: .articleTitles)
        try c.encode(savedAt, forKey: .savedAt)
    }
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
            favorites = Self.sorted(old.map { FavoriteIssue(issue: $0, articleTitles: [], savedAt: Date()) })
            save()
        }
    }

    func isFavorite(_ issueID: String) -> Bool {
        favorites.contains(where: { $0.id == issueID })
    }

    func isArticleFavorited(issue: MagazineIssue, article: ArticleItem) -> Bool {
        isArticleFavorited(issue: issue, articleTitle: article.title)
    }

    func isArticleFavorited(issue: MagazineIssue, articleTitle: String) -> Bool {
        favorites.contains(where: { $0.id == issue.id && $0.articleTitles.contains(articleTitle) })
    }

    /// 收藏 / 取消收藏整期（封面长按、详情页红心）
    func toggle(_ issue: MagazineIssue) {
        if isFavorite(issue.id) {
            favorites.removeAll(where: { $0.id == issue.id })
        } else {
            favorites.append(FavoriteIssue(issue: issue, articleTitles: [], savedAt: Date()))
            favorites = Self.sorted(favorites)
        }
        save()
    }

    /// 目录长按收藏文章：可收藏同一期的多篇文章。
    /// - 该期未收藏 → 收藏该期并记下这篇
    /// - 该期已收藏 → 追加这篇（同篇再次长按则取消这篇；取消后该期没有收藏文章了则整期移出收藏夹）
    func toggleArticle(issue: MagazineIssue, article: ArticleItem) {
        toggleArticle(issue: issue, articleTitle: article.title)
    }

    /// 同上，按文章标题收藏/取消（搜索结果卡片长按「收藏文章」时只有命中的标题，没有完整 ArticleItem）
    func toggleArticle(issue: MagazineIssue, articleTitle: String) {
        if let idx = favorites.firstIndex(where: { $0.id == issue.id }) {
            var titles = favorites[idx].articleTitles
            if let existing = titles.firstIndex(of: articleTitle) {
                titles.remove(at: existing)
                if titles.isEmpty {
                    favorites.remove(at: idx)
                } else {
                    favorites[idx] = FavoriteIssue(issue: issue, articleTitles: titles, savedAt: Date())
                }
            } else {
                titles.append(articleTitle)
                favorites[idx] = FavoriteIssue(issue: issue, articleTitles: titles, savedAt: Date())
            }
            favorites = Self.sorted(favorites)
        } else {
            favorites.append(FavoriteIssue(issue: issue, articleTitles: [articleTitle], savedAt: Date()))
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
