import SwiftUI

struct CoverGridView: View {
    @Bindable var service: LifeweekService
    @State private var favorites = FavoriteStore.shared
    @State private var searchText = ""
    @State private var selectedIssue: MagazineIssue?
    @State private var showFavorites = false
    @State private var onlineResults: [MagazineIssue] = []
    @State private var isOnlineSearching = false
    @State private var onlineSearchTask: Task<Void, Never>?

    private let columns = [
        GridItem(.adaptive(minimum: 160), spacing: 16)
    ]

    private var displayedIssues: [MagazineIssue] {
        let local = service.searchIssues(query: searchText)
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return local }
        var seen = Set(local.map(\.id))
        let remote = onlineResults.filter { seen.insert($0.id).inserted }
        return (local + remote).sorted { ($0.sortYear, $0.sortIssue) > ($1.sortYear, $1.sortIssue) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                // 顶部年份快速跳转栏
                YearQuickJumpBar(
                    years: service.availableYears,
                    selectedYear: service.selectedYear
                ) { year in
                    Task {
                        await service.jumpToYear(year)
                    }
                }

                if displayedIssues.isEmpty && !service.isLoading {
                    ContentUnavailableView.search(text: searchText)
                        .padding(.top, 60)
                } else {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(Array(displayedIssues.enumerated()), id: \.element.id) { index, issue in
                            let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let tocMatch = trimmedQuery.isEmpty ? nil : issue.firstTOCMatch(query: trimmedQuery)
                            Button {
                                selectedIssue = issue
                            } label: {
                                CoverCardView(issue: issue, tocMatch: tocMatch)
                            }
                            .buttonStyle(.plain)
                            // 长按弹出菜单：搜索命中目录文章时直接收藏这篇文章；否则收藏 / 取消收藏整期
                            .contextMenu {
                                if let tocMatch {
                                    let isArticleFav = favorites.isArticleFavorited(issue: issue, articleTitle: tocMatch)
                                    Button {
                                        favorites.toggleArticle(issue: issue, articleTitle: tocMatch)
                                    } label: {
                                        Label(
                                            isArticleFav ? "取消收藏" : "收藏文章",
                                            systemImage: isArticleFav ? "heart.slash" : "heart"
                                        )
                                    }
                                } else {
                                    Button {
                                        favorites.toggle(issue)
                                    } label: {
                                        Label(
                                            favorites.isFavorite(issue.id) ? "取消收藏" : "添加到收藏夹",
                                            systemImage: favorites.isFavorite(issue.id) ? "heart.slash" : "heart"
                                        )
                                    }
                                }
                            }
                            .onAppear {
                                // 滑到底部附近（倒数第 4 项）时自动触发加载下一页
                                if searchText.isEmpty && index >= displayedIssues.count - 4 {
                                    Task {
                                        await service.loadMoreIssues()
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)

                    // 底部加载状态视图（仅在非搜索过滤状态下展示分页尾）
                    if searchText.isEmpty {
                        PaginationFooterView(
                            isLoadingMore: service.isLoadingMore,
                            hasMore: service.hasMore,
                            errorMessage: service.loadMoreError
                        ) {
                            Task {
                                await service.loadMoreIssues()
                            }
                        }
                    }
                }
            }
            .navigationTitle("三联生活周刊")
            .scrollDismissesKeyboard(.immediately)
            // 恢复系统自带搜索框（与 v1.6 一致）：iOS 26 液态玻璃、底部位置、系统单一清除按钮
            .searchable(text: $searchText, prompt: "搜索")
            // 主界面右上角：已收藏期刊入口（红心样式）
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showFavorites = true
                    } label: {
                        Image(systemName: favorites.favorites.isEmpty ? "heart" : "heart.fill")
                            .foregroundStyle(favorites.favorites.isEmpty ? Color.primary : Color.red)
                    }
                    .accessibilityLabel("已收藏的期刊")
                }
            }
            .onChange(of: searchText) { _, newValue in
                onlineSearchTask?.cancel()
                // 输入变化时先清空上一轮联网结果，避免旧结果短暂残留
                onlineResults = []
                let query = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !query.isEmpty else {
                    isOnlineSearching = false
                    return
                }
                onlineSearchTask = Task {
                    // 逐字输入时做 220ms 防抖，本地结果即时刷新，联网结果稍后补齐
                    try? await Task.sleep(for: .milliseconds(220))
                    guard !Task.isCancelled else { return }
                    isOnlineSearching = true
                    let results = await OnlineIssueSearchService.search(query: query)
                    guard !Task.isCancelled else { return }
                    onlineResults = results
                    isOnlineSearching = false
                }
            }
            .refreshable {
                await service.refreshLatestIssues()
            }
            .sheet(item: $selectedIssue) { issue in
                NavigationStack {
                    IssueDetailView(issue: issue)
                        .toolbar {
                            // 右上角「关闭」改为收藏按钮（红心）；整页仍可下滑关闭
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    favorites.toggle(issue)
                                } label: {
                                    Image(systemName: favorites.isFavorite(issue.id) ? "heart.fill" : "heart")
                                        .foregroundStyle(favorites.isFavorite(issue.id) ? Color.red : Color.primary)
                                }
                                .accessibilityLabel(favorites.isFavorite(issue.id) ? "取消收藏" : "收藏本期")
                            }
                        }
                }
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showFavorites) {
                NavigationStack {
                    FavoritesView()
                }
                .presentationDragIndicator(.visible)
            }
            .task {
                if service.lastUpdated == nil {
                    await service.refreshLatestIssues()
                }
            }
        }
    }
}

private struct YearQuickJumpBar: View {
    let years: [Int?]
    let selectedYear: Int?
    let onSelect: (Int?) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(years, id: \.self) { year in
                    let isSelected = selectedYear == year
                    Button {
                        onSelect(year)
                    } label: {
                        Text(verbatim: year.map { "\($0)年" } ?? "全部年份")
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? AnyShapeStyle(.red) : AnyShapeStyle(.quaternary),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }
}

private struct PaginationFooterView: View {
    let isLoadingMore: Bool
    let hasMore: Bool
    let errorMessage: String?
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if isLoadingMore {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在加载往期...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let errorMessage {
                VStack(spacing: 6) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("重试", action: onRetry)
                        .font(.caption.bold())
                        .buttonStyle(.bordered)
                }
            } else if !hasMore {
                Text("已展示全部往期")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

private struct CoverCardView: View {
    let issue: MagazineIssue
    /// 文本搜索命中该期时，命中的目录文章标题（期号/封面标题命中时为 nil）
    var tocMatch: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                CachedAsyncImage(url: issue.coverImageURL)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .shadow(color: .black.opacity(0.12), radius: 6, y: 3)

                if issue.isLatest {
                    Text("最新")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.red, in: Capsule())
                        .padding(8)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(issue.issueNumber)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                Text(issue.title)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                    .foregroundStyle(.primary)

                if let tocMatch {
                    Text("目录：\(tocMatch)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Text(issue.publishDate)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
