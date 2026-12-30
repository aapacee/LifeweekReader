import SwiftUI

struct CoverGridView: View {
    @Bindable var service: LifeweekService
    @State private var searchText = ""
    @State private var searchResults: [MagazineIssue] = []
    @State private var selectedIssue: MagazineIssue?

    private let columns = [
        GridItem(.adaptive(minimum: 160), spacing: 16)
    ]

    private var displayedIssues: [MagazineIssue] {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? service.issues
            : searchResults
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

                if let errorMessage = service.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal)
                    .padding(.top, 4)
                }

                if displayedIssues.isEmpty && !service.isLoading {
                    ContentUnavailableView.search(text: searchText)
                        .padding(.top, 60)
                } else {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(Array(displayedIssues.enumerated()), id: \.element.id) { index, issue in
                            Button {
                                selectedIssue = issue
                            } label: {
                                CoverCardView(issue: issue)
                            }
                            .buttonStyle(.plain)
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
            .searchable(text: $searchText, prompt: "搜索期号、封面标题或目录文章")
            .onChange(of: searchText) { _, newValue in
                Task {
                    searchResults = await service.searchRemoteIssues(query: newValue)
                }
            }
            .refreshable {
                await service.refreshLatestIssues()
            }
            .sheet(item: $selectedIssue) { issue in
                NavigationStack {
                    IssueDetailView(issue: issue)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("关闭") {
                                    selectedIssue = nil
                                }
                            }
                        }
                }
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
                        Text(year.map { "\($0)年" } ?? "全部年份")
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

                Text(issue.publishDate)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
