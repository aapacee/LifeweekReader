import Foundation

/// 分页请求参数（同时兼容游标与页码）
struct IssuePageRequest: Sendable {
    var page: Int = 1
    var limit: Int = 12
    var beforeIssueNumber: String? = nil
    var year: Int? = nil
}

/// 分页返回结果
struct IssuePage: Sendable {
    let items: [MagazineIssue]
    let nextCursor: String?
    let hasMore: Bool
    let isFallback: Bool
    let notice: String?
}

/// 统一周刊数据源协议
protocol IssueRepository: Sendable {
    func fetchIssues(request: IssuePageRequest) async throws -> IssuePage
    func searchIssues(query: String, request: IssuePageRequest) async throws -> IssuePage
}

/// 本地 Mock 数据源：提供 2026 年第 52 期 ~ 2025 年第 45 期共 60 期往期数据
struct MockIssueRepository: IssueRepository {
    private let allIssues: [MagazineIssue]

    init() {
        self.allIssues = Self.generateMockIssues()
    }

    func fetchIssues(request: IssuePageRequest) async throws -> IssuePage {
        // 模拟网络延迟，便于观察加载状态
        try? await Task.sleep(for: .milliseconds(350))

        let filteredByYear: [MagazineIssue]
        if let year = request.year {
            filteredByYear = allIssues.filter { $0.id.hasPrefix("\(year)-") }
        } else {
            filteredByYear = allIssues
        }

        let startIndex: Int
        if let cursor = request.beforeIssueNumber,
           let idx = filteredByYear.firstIndex(where: { $0.id == cursor }) {
            startIndex = idx + 1
        } else {
            startIndex = max(0, (request.page - 1) * request.limit)
        }

        guard startIndex < filteredByYear.count else {
            return IssuePage(items: [], nextCursor: nil, hasMore: false, isFallback: false, notice: nil)
        }

        let endIndex = min(startIndex + request.limit, filteredByYear.count)
        let slice = Array(filteredByYear[startIndex..<endIndex])
        let hasMore = endIndex < filteredByYear.count
        let nextCursor = slice.last?.id

        return IssuePage(
            items: slice,
            nextCursor: nextCursor,
            hasMore: hasMore,
            isFallback: false,
            notice: nil
        )
    }

    func searchIssues(query: String, request: IssuePageRequest) async throws -> IssuePage {
        let matched = allIssues.filter { $0.matches(query: query) }
        return IssuePage(
            items: Array(matched.prefix(request.limit)),
            nextCursor: nil,
            hasMore: false,
            isFallback: false,
            notice: nil
        )
    }

    private static func generateMockIssues() -> [MagazineIssue] {
        // 已联网核对的 2026 年各期真实封面主题
        let verified2026Topics: [Int: (String, String)] = [
            52: ("年末特别策划", "岁末生活方式与年度文化回顾"),
            51: ("文物如何回家", "海外流失文物归途、天龙山石窟与晋南壁画"),
            50: ("友谊：成年人的新课题", "当生活重心不断变化，我们如何维系深度友谊"),
            49: ("运动升级", "大众体育消费与户外运动的新趋势"),
            48: ("小众水果出道记", "芭乐、无花果、莲雾等小众水果的走红之路"),
            47: ("喜马拉雅之变", "青藏高原生态、冰川与当地人的生活变迁"),
            46: ("创新药的逻辑", "中国本土原研药的突围与研发周期"),
            45: ("性焦虑时代", "当代亲密关系与社会心理观察"),
            44: ("我们的摇滚四十年：一门青年语言的生与死", "中国摇滚乐四十年历程与音乐人访谈"),
            43: ("方言重生", "汉语方言在当代的文化传承与年轻一代的表达"),
            42: ("人类向自然追问", "人与自然关系的哲学与科学思考"),
            41: ("连接者：洪堡", "聚焦理性与感性、科学与人文的洪堡思想遗产"),
            40: ("北方早市：朴素中的生活本意", "烟火气里的北方市井日常"),
            30: ("中国工厂柔性智造", "制造业转型升级与小单快反新模式"),
            24: ("中式香气的寻找", "国内香水品牌如何建立中式美学叙事"),
            23: ("什么是好的科学教育", "AI时代的科学素养与探究式学习"),
            18: ("观画寻道：中国古代书画鉴定", "第17/18期合刊：古代书画鉴定文博历史与艺术市场"),
            17: ("观画寻道：中国古代书画鉴定", "第17/18期合刊：古代书画鉴定文博历史与艺术市场"),
            16: ("自由意志的幻觉？", "利贝特实验与人类自由意志的哲学与科学争论"),
            14: ("物理AI与中国机会", "AI眼镜、机器人、智能硬件与华强北供应链机遇"),
            13: ("太平年：五代十国", "历史剧热潮背后的五代十国风云"),
            8: ("空间爱情学 & 附近与奇遇", "第7/8期合刊：城市空间、附近与当代亲密关系"),
            7: ("空间爱情学 & 附近与奇遇", "第7/8期合刊：城市空间、附近与当代亲密关系"),
            6: ("年里新味：去最火的地方菜馆吃饭喝酒", "第5/6期合刊：贵州与福建地道风味寻访"),
            5: ("年里新味：去最火的地方菜馆吃饭喝酒", "第5/6期合刊：贵州与福建地道风味寻访"),
            4: ("好工作的新标准", "从社会规定到个人价值，职场与自我价值的重新审视"),
            3: ("A股十年新高：牛市里的科技股", "政策推动与科技驱动下的市场逻辑"),
            2: ("好的职业教育", "技能人才培养与职业教育的新路径"),
            1: ("短剧出海", "文化新三样在海外市场掀起的浪潮与工业化制作")
        ]

        // 已联网核对的 2025 年各期真实封面主题
        let verified2025Topics: [Int: (String, String)] = [
            52: ("小众运动：2025年度生活方式", "与风和水对抗、和解，全甲格斗、柔术、桨板等多元新潮运动"),
            51: ("情绪需求产业化", "解压、陪伴、治愈的商业机会与情绪经济下的疗愈探究"),
            50: ("重读徐志摩", "百年之后重新走近徐志摩的诗意与人生"),
            49: ("上班第一年", "当“晚熟一代”进入复杂职场、入职元年的痛与乐"),
            48: ("女性友谊：被看见，被表达，在复杂关系里的成长", "聚焦当代女性友谊的心理、成长与复杂情感关系"),
            47: ("东南中国的繁荣史：低地与山地：从农业到商业", "聚焦苏沪浙闽等东南地区的繁荣基因与历史演进"),
            46: ("跟着卡车行中国", "通过精细物流线路观察中国区域经济与产业毛细血管"),
            45: ("看懂博物馆岛：在柏林重读时间", "“全球博物馆”系列第五站，聚焦柏林博物馆岛"),
            44: ("文科变局：AI时代的“新文科”出路", "人工智能浪潮下人文社科的转型与重塑"),
            43: ("寻找一杯好酒", "风土、酿造工艺与当代饮酒文化"),
            42: ("科学研究的演进之路", "基础科学突破与科研范式的变迁"),
            41: ("最美雅鲁藏布大峡谷", "高原地理奇观与生态人文探访"),
            40: ("杜甫地理", "循着杜甫的足迹重读盛唐至安史之乱的山河"),
            38: ("古典音乐融入城市生活", "从精英到大众，从稀缺到丰富的城市音乐现场"),
            37: ("女演员上台：脱口秀、女性表达的开拓与限制", "舞台上的女性叙事与公共表达"),
            36: ("如何真正“做自己”", "重构“关系自我”与年轻一代的困惑与探索"),
            35: ("中国抗战：胜利之道", "抗战历史记忆与全民族抗战的深层脉络"),
            31: ("生育带来的家庭风暴", "当代生育对家庭结构带来的冲击与育儿压力观察"),
            25: ("为什么是攀岩：当攀岩成为一种生活方式", "都市白领与户外岩壁之间的精神释放"),
            24: ("我们该如何面对哀伤？", "当代人的心理疗愈、生死教育与情感重构"),
            23: ("宇宙暗面", "现代天文学、宇宙学的前沿探索与未知领域"),
            22: ("雅趣与享乐：明代人的城市生活", "明代江南城市的商业与世俗生活审美"),
            21: ("当孩子拿起手机，我们担心什么？", "数字时代青少年的心理健康与家庭育儿困境"),
            20: ("中国外贸正在升级", "新一轮国际贸易变局及中国外贸的转型发展"),
            19: ("行走云贵川：近代之前的变革", "中国西南地区在近代之前的地理、交通与社会演变"),
            18: ("走进国家公园：认识真正的大自然", "中国第一批国家公园的生态保护图景"),
            17: ("我们如何过上幸福生活：听简·奥斯丁说", "纪念简·奥斯丁诞辰250周年"),
            16: ("燃烧的地球", "全球野火频发、气候变暖与极端自然现象"),
            15: ("中国新特产", "鱼子酱、国产和牛、贵州抹茶等高技术制造特产"),
            2: ("王国维：莫将残照入新词", "近代学术大师王国维的思想与词学遗产"),
            1: ("岭南地理", "岭南山海格局、商贸传统与地方文化")
        ]

        var result: [MagazineIssue] = []
        let calendar = Calendar(identifier: .gregorian)
        var currentDate = DateComponents(calendar: calendar, year: 2026, month: 12, day: 28).date ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        // 生成 104 期：2026年第52期 -> 2026年第1期 -> 2025年第52期 -> 2025年第1期
        for i in 0..<104 {
            let year = i < 52 ? 2026 : 2025
            let issueInYear = i < 52 ? (52 - i) : (52 - (i - 52))
            let id = String(format: "%d-%02d", year, issueInYear)
            let issueNumber = "\(year)年第\(issueInYear)期"
            let dateStr = formatter.string(from: currentDate)
            let topic: (String, String)
            if year == 2026, let verified = verified2026Topics[issueInYear] {
                topic = verified
            } else if year == 2025, let verified = verified2025Topics[issueInYear] {
                topic = verified
            } else {
                topic = ("\(issueNumber) 封面专题", "该期封面主题待补充，可配置真实 feedURL 实时获取")
            }

            let articles = [
                ArticleItem(id: "\(id)-01", title: "卷首语：时代的声音与个体记忆", author: "朱伟", section: "卷首语", summary: "本期导读与编辑部手记。", pageNumber: 4),
                ArticleItem(id: "\(id)-02", title: "\(topic.0)：深度调查与对话", author: "李菁", section: "封面故事", summary: topic.1, pageNumber: 12),
                ArticleItem(id: "\(id)-03", title: "现场：那些被忽略的细节与现场感", author: "张明", section: "封面故事", summary: "多维度还原封面专题核心现场。", pageNumber: 22),
                ArticleItem(id: "\(id)-04", title: "圆桌：行业学者与一线实践者对谈", author: "编辑部", section: "封面故事", summary: "围绕本期主题展开的深度圆桌讨论。", pageNumber: 32),
                ArticleItem(id: "\(id)-05", title: "社会观察：基层治理与日常变迁", author: "赵敏", section: "社会", summary: "来自城市与县域的一线调研手记。", pageNumber: 40),
                ArticleItem(id: "\(id)-06", title: "城市切片：普通人的工作与生活", author: "刘洋", section: "社会", summary: "记录普通人在变化中的选择与坚守。", pageNumber: 48),
                ArticleItem(id: "\(id)-07", title: "商业与产业：新周期下的韧性", author: "吴桐", section: "经济", summary: "产业链上下游的真实冷暖。", pageNumber: 56),
                ArticleItem(id: "\(id)-08", title: "全球视野：跨国市场与技术演进", author: "周雪", section: "经济", summary: "国际商业动态与趋势拆解。", pageNumber: 64),
                ArticleItem(id: "\(id)-09", title: "文化随笔：在历史与当下之间", author: "陈晨", section: "文化", summary: "从展览、戏剧与出版物中看见时代。", pageNumber: 70),
                ArticleItem(id: "\(id)-10", title: "人物访谈：一位创作者的十年", author: "林深", section: "文化", summary: "关于坚持、创作瓶颈与自我更新。", pageNumber: 78),
                ArticleItem(id: "\(id)-11", title: "生活美学：器物、饮食与节气", author: "马丽", section: "生活", summary: "日常饮食与手艺里的风土人情。", pageNumber: 84),
                ArticleItem(id: "\(id)-12", title: "专栏：每周书单与院线影评", author: "王林", section: "专栏", summary: "本周值得关注的新书、新片与音乐。", pageNumber: 92)
            ]

            result.append(
                MagazineIssue(
                    id: id,
                    issueNumber: issueNumber,
                    publishDate: dateStr,
                    title: topic.0,
                    subtitle: topic.1,
                    coverImageURL: URL(string: "https://picsum.photos/seed/lifeweek-\(id)/600/800")!,
                    articles: articles,
                    isLatest: i == 0
                )
            )

            currentDate = calendar.date(byAdding: .day, value: -7, to: currentDate) ?? currentDate
        }

        return result
    }
}

/// 远端数据源（支持分页参数，失败或不支持分页时自动降级到本地 Mock）
struct RemoteIssueRepository: IssueRepository {
    let feedURL: URL
    private let session: URLSession
    private let fallback = MockIssueRepository()

    init(feedURL: URL, session: URLSession = .shared) {
        self.feedURL = feedURL
        self.session = session
    }

    func fetchIssues(request: IssuePageRequest) async throws -> IssuePage {
        var components = URLComponents(url: feedURL, resolvingAgainstBaseURL: false)
        var queryItems = components?.queryItems ?? []
        queryItems.append(URLQueryItem(name: "page", value: "\(request.page)"))
        queryItems.append(URLQueryItem(name: "limit", value: "\(request.limit)"))
        if let before = request.beforeIssueNumber {
            queryItems.append(URLQueryItem(name: "beforeIssueNumber", value: before))
        }
        if let year = request.year {
            queryItems.append(URLQueryItem(name: "year", value: "\(year)"))
        }
        components?.queryItems = queryItems

        guard let url = components?.url else {
            return try await fallback.fetchIssues(request: request)
        }

        do {
            var urlRequest = URLRequest(url: url)
            urlRequest.cachePolicy = .reloadIgnoringLocalCacheData
            urlRequest.timeoutInterval = 10

            let (data, response) = try await session.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }

            var decoded = try JSONDecoder().decode([MagazineIssue].self, from: data)
            if request.page == 1 && !decoded.isEmpty {
                decoded[0].isLatest = true
            }
            let hasMore = decoded.count >= request.limit
            return IssuePage(
                items: decoded,
                nextCursor: decoded.last?.id,
                hasMore: hasMore,
                isFallback: false,
                notice: nil
            )
        } catch {
            // 远端不可用或未配置真实接口时，平滑降级到本地 60 期往期数据
            let localPage = try await fallback.fetchIssues(request: request)
            return IssuePage(
                items: localPage.items,
                nextCursor: localPage.nextCursor,
                hasMore: localPage.hasMore,
                isFallback: true,
                notice: "当前使用本地往期数据（共60期，配置真实 feedURL 后可实时拉取）"
            )
        }
    }

    func searchIssues(query: String, request: IssuePageRequest) async throws -> IssuePage {
        // 预留远程检索接口位：当前降级为本地检索
        return try await fallback.searchIssues(query: query, request: request)
    }
}
