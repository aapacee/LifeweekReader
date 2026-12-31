import Foundation

/// 联网检索三联生活网官方数字刊期刊库（1995–2026 年，含 2024 及更早往期）
enum OnlineIssueSearchService {
    private static let endpoint = "https://www.lifeweek.com.cn/api/magazine/periodical"

    /// 官方数字刊最早收录 1995 年第 1 期（总第 1 期）
    static let earliestYear = 1995
    static let latestYear = 2026
    static let allYears: [Int] = Array((earliestYear...latestYear).reversed())

    /// 按年份缓存官方期刊列表：实时搜索逐字输入时避免重复请求，输入「14」后再输「140」可秒回
    private actor YearCache {
        static let shared = YearCache()
        private var store: [Int: [MagazineIssue]] = [:]
        func value(for year: Int) -> [MagazineIssue]? { store[year] }
        func save(_ items: [MagazineIssue], for year: Int) { store[year] = items }
    }

    private struct APIResponse: Decodable {
        let model: Model?
        struct Model: Decodable {
            let list: [Periodical]?
        }
    }

    private struct Periodical: Decodable {
        let id: Int
        let name: String
        let pic: String
        let totalQiakn: String?
        let qikanMonth: Int?
        let qikanYear: Int
        let qikanNum: Int
        let qikanNumer: String
    }

    /// 从搜索词中识别 4 位年份，如「2024」「2024年第14期」
    private static func detectedYear(in query: String) -> Int? {
        let runs = query.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .filter { $0.count == 4 }
            .compactMap(Int.init)
        return runs.first(where: { (earliestYear...latestYear).contains($0) })
    }

    /// 联网检索并返回匹配的期数（按年份、期号倒序）
    static func search(query: String) async -> [MagazineIssue] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let years = detectedYear(in: trimmed).map { [$0] } ?? allYears
        var all: [MagazineIssue] = []

        // 分批并发请求，避免一次性发起过多连接；每批之间响应取消，输入变化时尽快停下
        let batchSize = 8
        var index = 0
        while index < years.count {
            if Task.isCancelled { return [] }
            let batch = Array(years[index..<min(index + batchSize, years.count)])
            index += batch.count
            let matched = await withTaskGroup(of: [MagazineIssue].self) { group in
                for year in batch {
                    group.addTask {
                        if Task.isCancelled { return [] }
                        let items = await fetchYear(year)
                        return items.filter { $0.matches(query: trimmed) }
                    }
                }
                var result: [MagazineIssue] = []
                for await items in group { result.append(contentsOf: items) }
                return result
            }
            all.append(contentsOf: matched)
        }

        var seen = Set<String>()
        return all
            .filter { seen.insert($0.id).inserted }
            .sorted { ($0.sortYear, $0.sortIssue) > ($1.sortYear, $1.sortIssue) }
    }

    /// 获取指定年份的全部官方期刊（供年份切换与联网搜索共用）
    static func fetchYear(_ year: Int) async -> [MagazineIssue] {
        if let cached = await YearCache.shared.value(for: year) { return cached }

        var components = URLComponents(string: endpoint)
        components?.queryItems = [
            URLQueryItem(name: "lineType", value: "1"),
            URLQueryItem(name: "magazineId", value: "1"),
            URLQueryItem(name: "pgNo", value: "1"),
            URLQueryItem(name: "rowNum", value: "60"),
            URLQueryItem(name: "year", value: "\(year)")
        ]
        guard let url = components?.url else { return [] }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return []
            }
            let decoded = try JSONDecoder().decode(APIResponse.self, from: data)
            let list = decoded.model?.list ?? []
            let items = list.compactMap { issue(from: $0) }
                .sorted { ($0.sortYear, $0.sortIssue) > ($1.sortYear, $1.sortIssue) }
            await YearCache.shared.save(items, for: year)
            return items
        } catch {
            return []
        }
    }

    private static func issue(from item: Periodical) -> MagazineIssue? {
        let firstNumber = item.qikanNumer.components(separatedBy: "/").first ?? "\(item.qikanNum)"
        let number = Int(firstNumber.trimmingCharacters(in: .whitespaces)) ?? item.qikanNum
        let id = String(format: "%d-%02d", item.qikanYear, number)
        let httpsPic = item.pic.replacingOccurrences(of: "http://", with: "https://")
        guard let coverURL = URL(string: httpsPic) else { return nil }

        // 优先从封面图路径中提取出版日期（/bg/YYYYMMDD/）
        let dateText: String
        if let range = httpsPic.range(of: #"/bg/(\d{4})(\d{2})(\d{2})/"#, options: .regularExpression) {
            let digits = httpsPic[range].filter(\.isNumber)
            if digits.count == 8 {
                let y = digits.prefix(4), m = digits.dropFirst(4).prefix(2), d = digits.dropFirst(6).prefix(2)
                dateText = "\(y)-\(m)-\(d)"
            } else {
                dateText = "\(item.qikanYear)-\(item.qikanMonth.map { String(format: "%02d", $0) } ?? "01")"
            }
        } else {
            dateText = "\(item.qikanYear)-\(item.qikanMonth.map { String(format: "%02d", $0) } ?? "01")"
        }

        let totalText = item.totalQiakn.map { "总第\($0)期 · " } ?? ""
        // 1995–2026 全部目录均来自本地打包的官方目录库（含文章 ID，可进入 App 内阅读）
        let articles = OfficialCatalogStore.shared.articles(forOfficialID: item.id, issueID: id)
        return MagazineIssue(
            id: id,
            issueNumber: "\(item.qikanYear)年第\(item.qikanNumer)期",
            publishDate: dateText,
            title: item.name,
            subtitle: "\(totalText)三联生活网官方期刊",
            coverImageURL: coverURL,
            articles: articles,
            isLatest: false,
            officialURL: URL(string: "https://www.lifeweek.com.cn/magazine/\(item.id)")
        )
    }
}
