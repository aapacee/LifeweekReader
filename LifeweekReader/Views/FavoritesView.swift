import SwiftUI

/// 收藏夹：只展示期刊卡片（与搜索结果卡片同款）
/// 卡片含封面、期号、标题、可选的「目录：<文章>」行（在目录长按收藏文章时显示）与日期
struct FavoritesView: View {
    @State private var favorites = FavoriteStore.shared
    @State private var selectedIssue: MagazineIssue?

    private let columns = [
        GridItem(.adaptive(minimum: 160), spacing: 16)
    ]

    var body: some View {
        Group {
            if favorites.favorites.isEmpty {
                ContentUnavailableView(
                    "还没有收藏的期刊",
                    systemImage: "heart",
                    description: Text("打开任意一期，点右上角的 ♥ 或在目录里长按文章即可收藏")
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(favorites.favorites) { fav in
                            Button {
                                selectedIssue = fav.issue
                            } label: {
                                CoverCardView(issue: fav.issue, articleTitles: fav.articleTitles) {
                                    favorites.remove(fav.id)
                                }
                            }
                            .buttonStyle(.plain)
                            // 长按弹出菜单：从收藏夹移除
                            .contextMenu {
                                Button(role: .destructive) {
                                    favorites.remove(fav.id)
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
}

/// 收藏页封面卡片：与搜索结果的 CoverCardView 同款样式，右上角常驻红心可取消收藏
private struct CoverCardView: View {
    let issue: MagazineIssue
    let articleTitles: [String]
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

                // 收藏的每一篇文章各占一行（同一期可收藏多篇）
                ForEach(articleTitles, id: \.self) { title in
                    Text("目录：\(title)")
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
