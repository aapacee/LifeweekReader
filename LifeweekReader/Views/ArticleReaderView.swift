import SwiftUI
import WebKit

/// App 内文章阅读页：参考 Apple Books 的排版（苹方字体、舒展行距、纸感底色、字号与主题可调）
struct ArticleReaderView: View {
    let issue: MagazineIssue
    let article: ArticleItem

    @State private var document: ArticleDocument?
    @State private var articleFavorites = ArticleFavoriteStore.shared
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showStylePanel = false
    @AppStorage("readerFontSize") private var fontSize: Double = 19
    @AppStorage("readerTheme") private var themeRaw: String = ReaderTheme.paper.rawValue

    private var theme: ReaderTheme { ReaderTheme(rawValue: themeRaw) ?? .paper }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            content
        }
        .navigationTitle(article.section)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // 书签：收藏 / 取消收藏本篇（红心书签）
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    articleFavorites.toggle(issue: issue, article: article)
                } label: {
                    Image(systemName: articleFavorites.isFavorite(issue: issue, article: article) ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(articleFavorites.isFavorite(issue: issue, article: article) ? Color.red : Color.primary)
                }
                .accessibilityLabel(articleFavorites.isFavorite(issue: issue, article: article) ? "取消收藏文章" : "收藏文章")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showStylePanel = true
                } label: {
                    Text("Aa")
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                }
                .accessibilityLabel("阅读设置")
            }
        }
        .sheet(isPresented: $showStylePanel) {
            ReaderStylePanel(fontSize: $fontSize, themeRaw: $themeRaw)
                .presentationDetents([.height(240)])
                .presentationDragIndicator(.visible)
        }
        .task(id: article.id) {
            await load()
        }
    }

    @ViewBuilder
    private var content: some View {
        if let document {
            ReaderWebView(
                document: document,
                issue: issue,
                article: article,
                fontSize: fontSize,
                theme: theme
            )
        } else if isLoading {
            VStack(spacing: 14) {
                ProgressView()
                Text("正在加载正文…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            VStack(spacing: 16) {
                Image(systemName: "doc.text")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text(errorMessage ?? "正文加载失败")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if article.articleID != nil {
                    Button("重新加载") {
                        Task { await load() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(32)
        }
    }

    @MainActor
    private func load() async {
        guard let articleID = article.articleID else {
            isLoading = false
            errorMessage = "该文章暂无正文"
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            document = try await ArticleReaderService.fetch(articleID: articleID)
        } catch {
            document = nil
            errorMessage = "网络异常，正文加载失败，请稍后重试"
        }
        isLoading = false
    }
}

// MARK: - 阅读主题

private enum ReaderTheme: String, CaseIterable, Identifiable {
    case paper
    case white
    case night

    var id: String { rawValue }

    var name: String {
        switch self {
        case .paper: return "纸感"
        case .white: return "白色"
        case .night: return "夜间"
        }
    }

    var background: Color {
        switch self {
        case .paper: return Color(red: 0.984, green: 0.972, blue: 0.945)
        case .white: return .white
        case .night: return Color(red: 0.059, green: 0.059, blue: 0.067)
        }
    }
}

// MARK: - 字号与主题面板

private struct ReaderStylePanel: View {
    @Binding var fontSize: Double
    @Binding var themeRaw: String

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 14) {
                Text("A")
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .foregroundStyle(.secondary)
                Slider(value: $fontSize, in: 15...26, step: 1)
                    .tint(.red)
                Text("A")
                    .font(.system(size: 24, weight: .medium, design: .serif))
                    .foregroundStyle(.primary)
            }

            HStack(spacing: 26) {
                ForEach(ReaderTheme.allCases) { theme in
                    let isSelected = themeRaw == theme.rawValue
                    Button {
                        themeRaw = theme.rawValue
                    } label: {
                        VStack(spacing: 7) {
                            Circle()
                                .fill(theme.background)
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            isSelected ? Color.red : Color.secondary.opacity(0.35),
                                            lineWidth: isSelected ? 2.5 : 1
                                        )
                                )
                                .overlay(
                                    Text("文")
                                        .font(.system(size: 14, weight: .medium, design: .serif))
                                        .foregroundStyle(theme == .night ? Color.white.opacity(0.85) : Color.black.opacity(0.7))
                                )
                            Text(theme.name)
                                .font(.caption2)
                                .foregroundStyle(isSelected ? .primary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(verbatim: "字号 \(Int(fontSize))")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
    }
}

// MARK: - WKWebView 渲染正文

private struct ReaderWebView: UIViewRepresentable {
    let document: ArticleDocument
    let issue: MagazineIssue
    let article: ArticleItem
    let fontSize: Double
    let theme: ReaderTheme

    final class Coordinator {
        var loadedKey: String?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false

        context.coordinator.loadedKey = reloadKey
        webView.loadHTMLString(makeHTML(), baseURL: nil)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.loadedKey != reloadKey {
            context.coordinator.loadedKey = reloadKey
            webView.loadHTMLString(makeHTML(), baseURL: nil)
        } else {
            let js = "if (typeof applyStyle === 'function') { applyStyle(\(fontSize), '\(theme.rawValue)'); }"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private var reloadKey: String { "\(document.id)-\(theme.rawValue)" }

    private func makeHTML() -> String {
        ReaderHTMLBuilder.make(
            document: document,
            issue: issue,
            article: article,
            fontSize: fontSize,
            theme: theme
        )
    }
}

// MARK: - HTML 排版模板

private enum ReaderHTMLBuilder {
    static func make(
        document: ArticleDocument,
        issue: MagazineIssue,
        article: ArticleItem,
        fontSize: Double,
        theme: ReaderTheme
    ) -> String {
        let kicker = [article.section, issue.issueNumber]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        var metaParts: [String] = []
        if let authors = document.authors, !authors.isEmpty {
            metaParts.append(escape(authors))
        }
        if let readTime = document.readTime, !readTime.isEmpty {
            metaParts.append("阅读约 \(escape(readTime))")
        }
        if let publishTime = document.publishTime, !publishTime.isEmpty {
            metaParts.append(escape(publishTime))
        }
        let metaHTML = metaParts.map { "<span>\($0)</span>" }.joined()

        let leadHTML: String
        if let lead = document.lead, !lead.isEmpty {
            leadHTML = "<p class=\"lead\">\(escape(lead))</p>"
        } else {
            leadHTML = ""
        }

        let bodySource = stripLeadingDuplicateParagraph(from: document.contentHTML, lead: document.lead)
        let trimmedBody = bodySource.trimmingCharacters(in: .whitespacesAndNewlines)
        let bodyHTML = trimmedBody.isEmpty
            ? "<p class=\"empty\">该栏目暂无正文内容。</p>"
            : trimmedBody

        let footerHTML: String
        if trimmedBody.isEmpty {
            footerHTML = ""
        } else if document.isPreview {
            footerHTML = """
            <div class="note preview-note">
              <div class="note-title">试读结束</div>
              以上为官方公开的试读段落，完整正文需在三联数字刊订阅后阅读。
            </div>
            """
        } else {
            footerHTML = "<div class=\"end\">· 完 ·</div>"
        }

        return """
        <!DOCTYPE html>
        <html lang="zh-CN" data-theme="\(theme.rawValue)">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, viewport-fit=cover">
        <style>
        :root {
          --fs: \(Int(fontSize))px;
          --bg: #fbf8f1;
          --fg: #1f1d1a;
          --muted: #7b7469;
          --accent: #b02a1e;
          --card: rgba(0, 0, 0, 0.045);
          --rule: rgba(0, 0, 0, 0.08);
        }
        html[data-theme="white"] {
          --bg: #ffffff;
          --fg: #1c1c1e;
          --muted: #8e8e93;
          --accent: #c22a1e;
          --card: rgba(0, 0, 0, 0.04);
          --rule: rgba(0, 0, 0, 0.08);
        }
        html[data-theme="night"] {
          --bg: #0f0f11;
          --fg: #d9d6cf;
          --muted: #8b8b90;
          --accent: #e2604f;
          --card: rgba(255, 255, 255, 0.06);
          --rule: rgba(255, 255, 255, 0.1);
        }
        * { -webkit-tap-highlight-color: transparent; box-sizing: border-box; }
        html, body { background: var(--bg); }
        body {
          margin: 0;
          color: var(--fg);
          font-family: "PingFang SC", -apple-system, "Helvetica Neue", "Hiragino Sans GB", sans-serif;
          font-size: var(--fs);
          font-variant-numeric: lining-nums tabular-nums;
          font-feature-settings: "lnum" 1, "tnum" 1;
          line-height: 1.86;
          letter-spacing: 0.012em;
          -webkit-font-smoothing: antialiased;
          -webkit-text-size-adjust: 100%;
          word-break: break-word;
        }
        .reader {
          max-width: 700px;
          margin: 0 auto;
          padding: 26px 24px 110px;
        }
        .kicker {
          font-family: -apple-system, "PingFang SC", "Helvetica Neue", sans-serif;
          font-size: 0.7em;
          font-weight: 600;
          letter-spacing: 0.12em;
          color: var(--accent);
          margin: 0 0 12px;
        }
        h1.title {
          font-size: 1.72em;
          line-height: 1.32;
          font-weight: 700;
          letter-spacing: 0.005em;
          margin: 0 0 14px;
        }
        .meta {
          font-family: -apple-system, "PingFang SC", "Helvetica Neue", sans-serif;
          font-size: 0.76em;
          color: var(--muted);
          display: flex;
          flex-wrap: wrap;
          gap: 4px 16px;
          padding-bottom: 18px;
          margin-bottom: 24px;
          border-bottom: 1px solid var(--rule);
        }
        .lead {
          font-size: 1.02em;
          line-height: 1.82;
          color: var(--muted);
          margin: 0 0 1.5em;
          text-align: justify;
        }
        .body p {
          margin: 0 0 1.1em;
          text-align: justify;
        }
        .body p.empty {
          color: var(--muted);
          text-align: center;
          margin-top: 2em;
        }
        .body img {
          max-width: 100% !important;
          height: auto !important;
          display: block;
          margin: 1.6em auto;
          border-radius: 8px;
        }
        .body figure { margin: 1.6em 0; }
        .body center {
          font-family: -apple-system, "PingFang SC", "Helvetica Neue", sans-serif;
          font-size: 0.78em;
          color: var(--muted);
          line-height: 1.6;
        }
        .body h2, .body h3 {
          font-size: 1.14em;
          line-height: 1.45;
          margin: 1.7em 0 0.7em;
        }
        .body blockquote {
          margin: 1.5em 0;
          padding: 0.1em 0 0.1em 1em;
          border-left: 3px solid var(--accent);
          color: var(--muted);
        }
        .body strong, .body b { font-weight: 700; }
        .body a { color: inherit; text-decoration: none; pointer-events: none; }
        .body span, .body font {
          font-size: inherit !important;
          line-height: inherit !important;
          font-family: inherit !important;
          color: inherit !important;
        }
        .note {
          font-family: -apple-system, "PingFang SC", "Helvetica Neue", sans-serif;
          font-size: 0.78em;
          line-height: 1.7;
          color: var(--muted);
          background: var(--card);
          border-radius: 14px;
          padding: 16px 18px;
          margin-top: 30px;
          text-align: center;
        }
        .note.preview-note { border: 1px solid var(--rule); }
        .note-title {
          font-weight: 600;
          color: var(--fg);
          letter-spacing: 0.08em;
          margin-bottom: 4px;
        }
        .end {
          text-align: center;
          color: var(--muted);
          font-size: 0.72em;
          letter-spacing: 0.24em;
          margin: 32px 0 0;
          font-family: -apple-system, "PingFang SC", sans-serif;
        }
        </style>
        </head>
        <body>
        <div class="reader">
          <div class="kicker">\(escape(kicker))</div>
          <h1 class="title">\(escape(document.title.isEmpty ? article.title : document.title))</h1>
          <div class="meta">\(metaHTML)</div>
          \(leadHTML)
          <div class="body">\(bodyHTML)</div>
          \(footerHTML)
        </div>
        <script>
        function applyStyle(fs, theme) {
          document.documentElement.style.setProperty('--fs', fs + 'px');
          document.documentElement.setAttribute('data-theme', theme);
        }
        document.addEventListener('click', function (e) { e.preventDefault(); }, true);
        </script>
        </body>
        </html>
        """
    }

    /// 若导语与正文首段重复，则去掉正文首段，避免阅读时重复出现
    private static func stripLeadingDuplicateParagraph(from html: String, lead: String?) -> String {
        guard let lead, !lead.isEmpty else { return html }
        guard let regex = try? NSRegularExpression(pattern: "^\\s*<p[^>]*>(.*?)</p>", options: [.dotMatchesLineSeparators]) else {
            return html
        }
        let ns = html as NSString
        guard let match = regex.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)) else {
            return html
        }
        let firstPlain = ArticleReaderService.plainText(from: ns.substring(with: match.range(at: 1)))
        let leadPlain = ArticleReaderService.plainText(from: lead)
        let probe = String(leadPlain.prefix(12))
        if !probe.isEmpty && firstPlain.hasPrefix(probe) {
            return ns.replacingCharacters(in: match.range, with: "")
        }
        return html
    }

    private static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
