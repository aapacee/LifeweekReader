import Foundation

/// 单篇文章条目（目录项）
struct ArticleItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let author: String?
    let section: String
    let summary: String?
    let pageNumber: Int?
}

/// 单期《三联生活周刊》数据模型
struct MagazineIssue: Identifiable, Codable, Hashable {
    let id: String
    /// 期号，例如 "2026年第52期" 或 "总第1418期"
    let issueNumber: String
    /// 出版日期，例如 "2026-12-28"
    let publishDate: String
    /// 封面主标题
    let title: String
    /// 封面副标题
    let subtitle: String?
    /// 封面图片 URL
    let coverImageURL: URL
    /// 本期目录
    let articles: [ArticleItem]
    /// 是否为最新一期
    var isLatest: Bool = false

    /// 用于搜索的综合匹配文本
    func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }
        if issueNumber.localizedCaseInsensitiveContains(q) { return true }
        if title.localizedCaseInsensitiveContains(q) { return true }
        if let subtitle, subtitle.localizedCaseInsensitiveContains(q) { return true }
        return articles.contains { article in
            article.title.localizedCaseInsensitiveContains(q) ||
            (article.author?.localizedCaseInsensitiveContains(q) ?? false) ||
            article.section.localizedCaseInsensitiveContains(q)
        }
    }
}
