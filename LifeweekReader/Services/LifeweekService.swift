import Foundation
import Observation

/// 负责管理《三联生活周刊》分页拉取、年份筛选、刷新与远程搜索预留
@Observable
final class LifeweekService {
    var issues: [MagazineIssue] = []
    var isLoading = false
    var isLoadingMore = false
    var hasMore = true
    var lastUpdated: Date?
    var errorMessage: String?
    var loadMoreError: String?

    /// 顶部年份快速跳转：默认 2026 年，覆盖官方数字刊 1995–2026 全部年份
    var selectedYear: Int? = 2026
    let availableYears: [Int?] = OnlineIssueSearchService.allYears.map { Optional($0) }

    private var currentPage = 1
    private var nextCursor: String? = nil
    private let pageSize = 12
    private let repository: IssueRepository

    init(
        feedURL: URL = URL(string: "https://example.com/api/lifeweek/issues.json")!,
        repository: IssueRepository? = nil
    ) {
        self.repository = repository ?? RemoteIssueRepository(feedURL: feedURL)
    }

    /// 刷新最新一期并重置分页游标
    @MainActor
    func refreshLatestIssues() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        loadMoreError = nil
        currentPage = 1
        nextCursor = nil
        defer { isLoading = false }

        // 2024 及更早年份直接联网读取三联生活网官方期刊库
        if let year = selectedYear, year < 2025 {
            let remote = await OnlineIssueSearchService.fetchYear(year)
            self.issues = remote
            self.nextCursor = nil
            self.hasMore = false
            self.errorMessage = remote.isEmpty ? "\(year) 年在线期刊加载失败，请检查网络" : nil
            self.lastUpdated = Date()
            return
        }

        do {
            let request = IssuePageRequest(
                page: 1,
                limit: pageSize,
                beforeIssueNumber: nil,
                year: selectedYear
            )
            let result = try await repository.fetchIssues(request: request)
            self.issues = result.items
            self.nextCursor = result.nextCursor
            self.hasMore = result.hasMore
            self.errorMessage = result.notice
            self.lastUpdated = Date()
        } catch {
            self.errorMessage = "刷新失败，请检查网络后重试"
        }
    }

    /// 无限下滑加载下一页更早的期数
    @MainActor
    func loadMoreIssues() async {
        guard !isLoading, !isLoadingMore, hasMore, (selectedYear ?? 2026) >= 2025 else { return }
        isLoadingMore = true
        loadMoreError = nil
        defer { isLoadingMore = false }

        let nextPage = currentPage + 1
        do {
            let request = IssuePageRequest(
                page: nextPage,
                limit: pageSize,
                beforeIssueNumber: nextCursor,
                year: selectedYear
            )
            let result = try await repository.fetchIssues(request: request)

            // 去重追加
            let existingIDs = Set(issues.map(\.id))
            let newItems = result.items.filter { !existingIDs.contains($0.id) }
            self.issues.append(contentsOf: newItems)

            self.currentPage = nextPage
            self.nextCursor = result.nextCursor
            self.hasMore = result.hasMore
        } catch {
            self.loadMoreError = "加载更多失败，请点击重试"
        }
    }

    /// 顶部年份快速跳转
    @MainActor
    func jumpToYear(_ year: Int?) async {
        guard selectedYear != year else { return }
        selectedYear = year
        await refreshLatestIssues()
    }

    /// 全量同步检索：覆盖已加载期数与本地 104 期完整目录，避免异步搜索结果乱序覆盖
    @MainActor
    func searchIssues(query: String) -> [MagazineIssue] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return issues }

        var seen = Set<String>()
        var matched: [MagazineIssue] = []
        for issue in (issues + MockIssueRepository.shared.allIssues) {
            guard seen.insert(issue.id).inserted else { continue }
            if issue.matches(query: trimmed) {
                matched.append(issue)
            }
        }
        return matched.sorted { $0.id > $1.id }
    }
}
