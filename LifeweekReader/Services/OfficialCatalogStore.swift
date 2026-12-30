import Foundation

/// 本地打包的官方期刊目录（数据来源：三联生活网官方 chapterList 接口）
/// 覆盖 1995–2026 年全部 1415 期、约 5.5 万篇文章标题，保留官方栏目顺序与文章 ID。
struct OfficialCatalogStore: Sendable {
    private struct CatalogArticle: Decodable, Sendable {
        let i: Int?
        let t: String
    }

    private struct CatalogSection: Decodable, Sendable {
        let s: String
        let a: [CatalogArticle]
    }

    private struct Payload: Decodable, Sendable {
        let index: [String: Int]
        let catalogs: [String: [CatalogSection]]
    }

    static let shared = OfficialCatalogStore()

    /// 「年份-两位期号」（如 2026-14）→ 官方期刊 id
    private let index: [String: Int]
    /// 官方期刊 id → 按栏目分组的目录
    private let catalogs: [String: [CatalogSection]]

    private init() {
        guard let url = Bundle.main.url(forResource: "OfficialIssueCatalogs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Payload.self, from: data) else {
            self.index = [:]
            self.catalogs = [:]
            return
        }
        self.index = decoded.index
        self.catalogs = decoded.catalogs
    }

    /// 通过「2026-14」这样的期号取得官方期刊 id
    func officialID(forIssueID issueID: String) -> Int? {
        index[issueID]
    }

    /// 该期是否已收录官方目录
    func hasCatalog(forIssueID issueID: String) -> Bool {
        guard let officialID = index[issueID] else { return false }
        return !(catalogs[String(officialID)]?.isEmpty ?? true)
    }

    /// 返回该期官方目录：优先按官方期刊 id 匹配，其次按期号字符串匹配
    func articles(forOfficialID officialID: Int?, issueID: String) -> [ArticleItem] {
        let resolvedID = officialID ?? index[issueID]
        guard let resolvedID, let sections = catalogs[String(resolvedID)] else { return [] }

        var items: [ArticleItem] = []
        for (sectionIndex, section) in sections.enumerated() {
            for (articleIndex, article) in section.a.enumerated() {
                items.append(
                    ArticleItem(
                        id: "\(issueID)-\(sectionIndex)-\(articleIndex)",
                        title: article.t,
                        author: nil,
                        section: section.s,
                        summary: nil,
                        pageNumber: nil,
                        articleID: article.i
                    )
                )
            }
        }
        return items
    }
}
