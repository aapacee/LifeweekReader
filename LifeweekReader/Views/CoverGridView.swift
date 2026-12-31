import SwiftUI

struct CoverGridView: View {
    @Bindable var service: LifeweekService
    @State private var searchText = ""
    @State private var selectedIssue: MagazineIssue?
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

                if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && (isOnlineSearching || !onlineResults.isEmpty) {
                    HStack(spacing: 8) {
                        if isOnlineSearching {
                            ProgressView()
                                .controlSize(.small)
                            Text("正在联网检索三联生活网官方期刊（1995–2026）…")
                        } else {
                            Image(systemName: "globe")
                            Text(verbatim: "联网命中 \(onlineResults.count) 期官方期刊（含往年）")
                        }
                        Spacer()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                    .padding(.top, 4)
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
            .scrollDismissesKeyboard(.immediately)
            // 搜索框固定在底部（与 v1.6 系统 .searchable 位置一致），液态玻璃材质
            .safeAreaInset(edge: .bottom) {
                SearchField(text: $searchText)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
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

/// 自绘搜索框：绑定即时生效（输入即搜，无需按键盘搜索键），右侧只保留一个清除按钮
private struct SearchField: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("搜索", text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFocused)
                .font(.system(size: 16))

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索内容")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        // iOS 26+ 液态玻璃：与系统 .searchable 观感一致
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 13))
        .padding(.horizontal)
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
