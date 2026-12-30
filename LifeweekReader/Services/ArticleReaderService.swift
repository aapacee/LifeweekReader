import Foundation

/// 单篇文章正文（App 内阅读）
struct ArticleDocument: Sendable {
    let id: Int
    let title: String
    let authors: String?
    let section: String?
    let issueTitle: String?
    let publishTime: String?
    let lead: String?
    let contentHTML: String
    let coverImageURL: URL?
    let readTime: String?
    /// 官方公开接口仅返回试读段落（完整正文需订阅三联数字刊）
    let isPreview: Bool
}

/// 读取三联生活网官方文章正文
enum ArticleReaderService {
    private struct APIResponse: Decodable {
        let success: Bool?
        let model: Model?
    }

    private struct Model: Decodable {
        let id: Int?
        let title: String?
        let aritcleAuthors: String?
        let lanmu: String?
        let daodu: String?
        let content: String?
        let pic: String?
        let readTime: String?
        let feeType: Int?
        let wordNum: Int?
        let zhuanlan: Zhuanlan?

        struct Zhuanlan: Decodable {
            let title: String?
            let pubTime: String?
        }
    }

    static func fetch(articleID: Int) async throws -> ArticleDocument {
        guard let url = URL(string: "https://www.lifeweek.com.cn/api/article/\(articleID)") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(APIResponse.self, from: data)
        guard let model = decoded.model else {
            throw URLError(.cannotParseResponse)
        }

        let html = sanitizeHTML(model.content ?? "")
        let plain = plainText(from: html)
        let wordNum = model.wordNum ?? 0
        let isPreview = (model.feeType ?? 0) != 0 && wordNum > 0 && plain.count < wordNum * 7 / 10

        var cover = model.pic?.replacingOccurrences(of: "http://", with: "https://")
        if cover?.isEmpty == true { cover = nil }
        let authors = model.aritcleAuthors?.trimmingCharacters(in: .whitespacesAndNewlines)
        let lead = model.daodu?.trimmingCharacters(in: .whitespacesAndNewlines)

        return ArticleDocument(
            id: model.id ?? articleID,
            title: model.title ?? "",
            authors: (authors?.isEmpty ?? true) ? nil : authors,
            section: model.lanmu,
            issueTitle: model.zhuanlan?.title,
            publishTime: model.zhuanlan?.pubTime,
            lead: (lead?.isEmpty ?? true) ? nil : lead,
            contentHTML: html,
            coverImageURL: cover.flatMap(URL.init(string:)),
            readTime: model.readTime,
            isPreview: isPreview
        )
    }

    /// 统一图片资源为 HTTPS，避免 App Transport Security 拦截
    static func sanitizeHTML(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "http://zdimg.lifeweek.com.cn", with: "https://zdimg.lifeweek.com.cn")
        s = s.replacingOccurrences(of: "http://image.ku.lifeweek.com.cn", with: "https://image.ku.lifeweek.com.cn")
        s = s.replacingOccurrences(of: "http://zdmedia.lifeweek.com.cn", with: "https://zdmedia.lifeweek.com.cn")
        return s
    }

    /// 去除 HTML 标签与常见实体，得到纯文本（用于统计字数、去重导语）
    static func plainText(from html: String) -> String {
        let noTags = html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let decoded = noTags
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
        return decoded.components(separatedBy: .whitespacesAndNewlines).joined()
    }
}
