import Foundation

/// 单篇文章条目（目录项）
struct ArticleItem: Identifiable, Codable, Hashable, Sendable {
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
struct MagazineIssue: Identifiable, Codable, Hashable, Sendable {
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

    /// 排序键：年份与期内序号（如 2026-14 → (2026, 14)）
    var sortYear: Int { Int(id.split(separator: "-").first ?? "") ?? 0 }
    var sortIssue: Int {
        let parts = id.split(separator: "-")
        return parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
    }

    /// 从「2026年第14期」「2026年第7/8期」这类字符串中提取年份与期号（合刊返回多个期号）
    private func parseYearAndIssues(from text: String) -> (year: Int?, issues: [Int]) {
        let runs = text.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        let numbers = runs.compactMap(Int.init)
        guard !numbers.isEmpty else { return (nil, []) }
        if numbers.count == 1 {
            let n = numbers[0]
            if (1900...2100).contains(n) { return (n, []) }
            return (nil, [n])
        }
        if (1900...2100).contains(numbers[0]) {
            return (numbers[0], Array(numbers.dropFirst()))
        }
        return (nil, numbers)
    }

    /// 是否为「纯期号/年份」检索（如 14、第14期、2026-14、2026年第14期、2026）
    private func isStrictNumberQuery(_ text: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "0123456789第年期-—–/／.．,，、· 　")
        var hasDigit = false
        for scalar in text.unicodeScalars {
            if CharacterSet.decimalDigits.contains(scalar) { hasDigit = true }
            else if !allowed.contains(scalar) { return false }
        }
        return hasDigit
    }

    /// 目录全文检索命中：返回首个匹配的文章标题（用于搜索结果卡片展示命中理由）
    /// 文本检索（如「自己」「AI」）会在全部目录文章的标题、作者与栏目里查找，
    /// 例如搜「自己」可命中 2026 年第 52 期目录中的《造房子，也建造自己》
    func firstTOCMatch(query: String) -> String? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return nil }
        for article in articles {
            if article.title.localizedCaseInsensitiveContains(q) { return article.title }
            if let author = article.author, author.localizedCaseInsensitiveContains(q) { return author }
            if article.section.localizedCaseInsensitiveContains(q) { return article.section }
        }
        return nil
    }

    /// 搜索匹配：
    /// - 纯数字/期号检索（如「14」）只按期号精确匹配，返回每一年的第 14 期，不再误命中标题、目录里的数字
    /// - 文本检索（如「自己」「AI」）按期号、封面标题、副标题与目录全文匹配（目录覆盖 1995–2026 全部期）
    func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }

        if isStrictNumberQuery(q) {
            let queryParts = parseYearAndIssues(from: q)
            let ownParts = parseYearAndIssues(from: issueNumber)
            guard queryParts.year != nil || !queryParts.issues.isEmpty else { return false }
            if let queryYear = queryParts.year, queryYear != ownParts.year { return false }
            if !queryParts.issues.isEmpty {
                guard ownParts.issues.contains(where: { queryParts.issues.contains($0) }) else { return false }
            }
            return true
        }

        // 文本包含匹配
        if issueNumber.localizedCaseInsensitiveContains(q) { return true }
        if title.localizedCaseInsensitiveContains(q) { return true }
        if let subtitle, subtitle.localizedCaseInsensitiveContains(q) { return true }
        return firstTOCMatch(query: q) != nil
    }
}
