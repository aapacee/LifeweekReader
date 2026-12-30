import Foundation

/// 单篇文章条目（目录项）
struct ArticleItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let author: String?
    let section: String
    let summary: String?
    let pageNumber: Int?
    /// 三联生活网官方文章 ID，用于 App 内阅读正文
    var articleID: Int? = nil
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
    /// 三联生活网官方在线期刊页（联网搜索结果）
    var officialURL: URL? = nil

    /// 从「2026年第14期」这类字符串中提取年份与年内期号
    private func parseYearAndIssue(from text: String) -> (year: Int?, issue: Int?) {
        let runs = text.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        let numbers = runs.compactMap(Int.init)
        if numbers.count >= 2 {
            return (numbers[0], numbers[1])
        } else if numbers.count == 1 {
            let n = numbers[0]
            if n >= 1900 && n <= 2100 {
                return (n, nil)
            }
            return (nil, n)
        }
        return (nil, nil)
    }

    /// 用于搜索的综合匹配文本（按期号数字、年份、封面标题、副标题与目录文章匹配）
    func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }

        // 文本包含匹配
        if issueNumber.localizedCaseInsensitiveContains(q) { return true }
        if title.localizedCaseInsensitiveContains(q) { return true }
        if let subtitle, subtitle.localizedCaseInsensitiveContains(q) { return true }
        if articles.contains(where: { article in
            article.title.localizedCaseInsensitiveContains(q) ||
            (article.author?.localizedCaseInsensitiveContains(q) ?? false) ||
            article.section.localizedCaseInsensitiveContains(q)
        }) {
            return true
        }

        // 期号智能匹配：输入「14」「第14期」「2026年第14期」「2026-14」均能命中对应期数
        let qParts = parseYearAndIssue(from: q)
        let ownParts = parseYearAndIssue(from: issueNumber)
        if let queryIssue = qParts.issue, let ownIssue = ownParts.issue, queryIssue == ownIssue {
            if let queryYear = qParts.year {
                return queryYear == ownParts.year
            }
            return true
        }
        if let queryYear = qParts.year, qParts.issue == nil, queryYear == ownParts.year {
            return true
        }
        return false
    }
}
