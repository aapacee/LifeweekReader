import SwiftUI

/// 已收藏的期刊列表：双列封面网格，点开直接看整本目录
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
