import SwiftUI

struct IssueDetailView: View {
    let issue: MagazineIssue

    /// 按栏目分组目录
    private var groupedSections: [(section: String, items: [ArticleItem])] {
        let grouped = Dictionary(grouping: issue.articles, by: \.section)
        return grouped
            .map { (section: $0.key, items: $0.value) }
            .sorted { ($0.items.first?.pageNumber ?? 0) < ($1.items.first?.pageNumber ?? 0) }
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
                    Text("该期来自三联生活网在线期刊库，暂未收录完整目录。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let url = issue.officialURL {
                        Link("前往三联生活网查看本期", destination: url)
                            .font(.subheadline.weight(.medium))
                    }
                }
            }

            ForEach(groupedSections, id: \.section) { group in
                Section(group.section) {
                    ForEach(group.items) { article in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(article.title)
                                    .font(.body.weight(.medium))
                                Spacer()
                                if let page = article.pageNumber {
                                    Text("P.\(page)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                            }

                            if let author = article.author, !author.isEmpty {
                                Text("作者：\(author)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if let summary = article.summary, !summary.isEmpty {
                                Text(summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(3)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .navigationTitle(issue.issueNumber)
        .navigationBarTitleDisplayMode(.inline)
    }
}
