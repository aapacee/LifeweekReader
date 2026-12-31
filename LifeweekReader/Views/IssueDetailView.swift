import SwiftUI

struct IssueDetailView: View {
    let issue: MagazineIssue
    @State private var favorites = FavoriteStore.shared

    /// 按栏目分组目录（保持目录原有顺序，不依赖页码）
    private var groupedSections: [(section: String, items: [ArticleItem])] {
        var order: [String] = []
        var buckets: [String: [ArticleItem]] = [:]
        for article in issue.articles {
            if buckets[article.section] == nil {
                order.append(article.section)
                buckets[article.section] = []
            }
            buckets[article.section]?.append(article)
        }
        return order.compactMap { section in
            guard let items = buckets[section] else { return nil }
            return (section: section, items: items)
        }
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    CachedAsyncImage(url: issue.coverImageURL)
                        .frame(width: 110, height: 146)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(issue.issueNumber)
                            .font(.subheadline.bold())
                            .foregroundStyle(.red)

                        Text(issue.title)
                            .font(.title3.bold())

                        if let subtitle = issue.subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 4)

                        Text("出版日期：\(issue.publishDate)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 6)
            }

            if issue.articles.isEmpty {
                Section {
                    Text("该期暂未收录目录。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(groupedSections, id: \.section) { group in
                Section(group.section) {
                    ForEach(group.items) { article in
                        let isFav = favorites.isArticleFavorited(issue: issue, article: article)
                        NavigationLink {
                            ArticleReaderView(issue: issue, article: article)
                        } label: {
                            ArticleRowView(article: article, isFavorited: isFav)
                        }
                        // 已收藏的文章：整行红底（与右上角红心同色），和普通行一眼区分
                        .listRowBackground(isFav ? AnyView(Color.red) : nil)
                        // 长按目录里的文章：弹出收藏菜单（收藏后收藏页该期卡片显示「目录：<本文>」）
                        .contextMenu {
                            Button {
                                favorites.toggleArticle(issue: issue, article: article)
                            } label: {
                                Label(
                                    isFav ? "取消收藏" : "收藏",
                                    systemImage: isFav ? "heart.slash" : "heart"
                                )
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(issue.issueNumber)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ArticleRowView: View {
    let article: ArticleItem
    /// 已收藏的文章：红底白字（与红心同色），保证对比度
    var isFavorited: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(article.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(isFavorited ? Color.white : Color.primary)
                Spacer()
                if let page = article.pageNumber {
                    Text(verbatim: "P.\(page)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isFavorited ? Color.white.opacity(0.85) : Color.secondary)
                }
            }

            if let author = article.author, !author.isEmpty {
                Text("作者：\(author)")
                    .font(.caption)
                    .foregroundStyle(isFavorited ? Color.white.opacity(0.9) : Color.secondary)
            }

            if let summary = article.summary, !summary.isEmpty {
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(isFavorited ? Color.white.opacity(0.9) : Color.secondary)
                    .lineLimit(3)
            }
        }
        .padding(.vertical, 2)
    }
}
