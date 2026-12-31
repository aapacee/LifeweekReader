import SwiftUI

/// 收藏夹：分段切换「期刊 / 文章」
/// - 期刊：双列封面网格，点开看整本目录，卡片红心 / 长按可取消收藏
/// - 文章：单篇文章列表（阅读页书签收藏），点开直接进阅读页
struct FavoritesView: View {
    @State private var favorites = FavoriteStore.shared
    @State private var articleFavorites = ArticleFavoriteStore.shared
    @State private var selectedIssue: MagazineIssue?
    @State private var mode = 0

    private let columns = [
        GridItem(.adaptive(minimum: 160), spacing: 16)
    ]

    var body: some View {
        VStack(spacing: 0) {
            Picker("收藏类型", selection: $mode) {
                Text("期刊").tag(0)
                Text("文章").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 6)
            .padding(.bottom, 4)

            if mode == 0 {
                issueGrid
            } else {
                articleList
            }
        }
        .navigationTitle("已收藏的期刊")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedIssue) { issue in
            NavigationStack {
                IssueDetailView(issue: issue)
                    .toolbar {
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
    }

    // MARK: - 期刊

    @ViewBuilder
    private var issueGrid: some View {
        if favorites.favorites.isEmpty {
            ContentUnavailableView(
                "还没有收藏的期刊",
                systemImage: "heart",
                description: Text("打开任意一期，点右上角的 ♥ 即可收藏")
            )
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(favorites.favorites) { issue in
                        Button {
                            selectedIssue = issue
                        } label: {
                            CoverCardView(issue: issue) {
                                favorites.remove(issue.id)
                            }
                        }
                        .buttonStyle(.plain)
                        // 长按弹出菜单：从收藏夹移除
                        .contextMenu {
                            Button(role: .destructive) {
                                favorites.remove(issue.id)
                            } label: {
                                Label("取消收藏", systemImage: "heart.slash")
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
        }
    }

    // MARK: - 文章

    @ViewBuilder
    private var articleList: some View {
        if articleFavorites.favorites.isEmpty {
            ContentUnavailableView(
                "还没有收藏的文章",
                systemImage: "bookmark",
                description: Text("阅读文章时点右上角的书签即可收藏")
            )
        } else {
            List {
                ForEach(articleFavorites.favorites) { item in
                    NavigationLink {
                        ArticleReaderView(issue: item.issue, article: item.article)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.article.title)
                                .font(.body.weight(.medium))
                                .lineLimit(2)

                            Text("\(item.issue.issueNumber) · \(item.article.section)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            articleFavorites.remove(id: item.id)
                        } label: {
                            Label("取消收藏", systemImage: "bookmark.slash")
                        }
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}

/// 收藏页封面卡片：右上角常驻红心，点击即取消收藏
private struct CoverCardView: View {
    let issue: MagazineIssue
    let onUnfavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                CachedAsyncImage(url: issue.coverImageURL)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .shadow(color: .black.opacity(0.12), radius: 6, y: 3)

                Button(action: onUnfavorite) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(.red, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(6)
                .accessibilityLabel("取消收藏")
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
