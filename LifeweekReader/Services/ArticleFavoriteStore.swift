import Foundation
import Observation

/// 收藏的单篇文章：同时保存所在期与文章快照，离线也能直接从收藏夹打开阅读页
struct FavoriteArticle: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let issue: MagazineIssue
    let article: ArticleItem
    let savedAt: Date
}

/// 文章收藏存储：UserDefaults 全量快照持久化（与期刊收藏同一套思路）
@Observable
final class ArticleFavoriteStore: @unchecked Sendable {
    static let shared = ArticleFavoriteStore()

    /// 已收藏文章（最新收藏的在前）
    private(set) var favorites: [FavoriteArticle] = []

    @ObservationIgnored private let key = "lifeweek.favorite.articles.v1"
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([FavoriteArticle].self, from: data) {
            favorites = decoded
        }
    }

    static func itemID(issue: MagazineIssue, article: ArticleItem) -> String {
        "\(issue.id)::\(article.id)"
    }

    func isFavorite(issue: MagazineIssue, article: ArticleItem) -> Bool {
        let id = Self.itemID(issue: issue, article: article)
        return favorites.contains(where: { $0.id == id })
    }

    /// 收藏 / 取消收藏单篇文章
    func toggle(issue: MagazineIssue, article: ArticleItem) {
        let id = Self.itemID(issue: issue, article: article)
        if favorites.contains(where: { $0.id == id }) {
            favorites.removeAll(where: { $0.id == id })
        } else {
            favorites.insert(
                FavoriteArticle(id: id, issue: issue, article: article, savedAt: Date()),
                at: 0
            )
        }
        save()
    }

    func remove(id: String) {
        favorites.removeAll(where: { $0.id == id })
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(favorites) else { return }
        defaults.set(data, forKey: key)
    }
}
