import Foundation

/// 本地打包的 2024 及更早年份官方期刊目录（数据来源：三联生活网官方 chapterList 接口）
/// 覆盖 1995–2024 年共 1315 期、5.2 万余篇文章标题，按栏目完整保留官方排序。
struct OfficialCatalogStore: Sendable {
    private struct Section: Decodable, Sendable {
        let s: String
        let t: [String]
    }

    static let shared = OfficialCatalogStore()

    /// key 为三联生活网官方期刊 id（如 2024 年第 52 期为 4745）
    private let catalogs: [String: [Section]]

    private init() {
        guard let url = Bundle.main.url(forResource: "OfficialIssueCatalogs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [Section]].self, from: data) else {
            self.catalogs = [:]
            return
        }
        self.catalogs = decoded
    }

    /// 该期是否已收录完整目录
    func hasCatalog(forOfficialID id: Int) -> Bool {
        guard let sections = catalogs[String(id)] else { return false }
        return !sections.isEmpty
    }

    /// 返回该期的官方目录（按栏目分组、保持官方顺序）
    func articles(forOfficialID id: Int, issueID: String) -> [ArticleItem] {
        guard let sections = catalogs[String(id)] else { return [] }
        var items: [ArticleItem] = []
        for (sectionIndex, section) in sections.enumerated() {
            for (articleIndex, title) in section.t.enumerated() {
                items.append(
                    ArticleItem(
                        id: "\(issueID)-\(sectionIndex)-\(articleIndex)",
                        title: title,
                        author: nil,
                        section: section.s,
                        summary: nil,
                        pageNumber: nil
                    )
                )
            }
        }
        return items
    }
}
