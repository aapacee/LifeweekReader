# 三联生活周刊封面与目录阅读器 (iOS SDK 27.0)

## 功能特性
- **封面墙**：自适应网格展示每期《三联生活周刊》官方封面、期号、出版日期与主标题，最新一期带有「最新」角标。
- **实时更新**：支持下拉刷新及启动自动拉取最新一期数据（已移除右上角手动刷新按钮）。
- **年份切换**：顶部年份栏覆盖三联生活网官方数字刊全部年份（2026 → 1995，最早为 1995 年第 1 期「总第 1 期」）；2025/2026 年使用本地完整目录，2024 及更早年份自动联网加载官方封面与标题。
- **全局搜索 + 联网检索**：本地瞬时检索 2025–2026 共 104 期；同时联网查询三联生活网 1995–2026 全库，可搜到 **2024、2023 乃至 1995 年**的任意期数（如「2024」「2024年第14期」「预制生活」），并显示官方封面与跳转链接。
- **目录详情**：点击任意一期封面，即可查看高清封面信息与按栏目分组的完整目录（1995–2026 共 1415 期，全部使用官方栏目目录）。
- **App 内阅读**：点击目录中任意文章即可进入阅读页，参考 Apple Books 排版（苹果苹方字体、舒展行距、纸感底色，数字统一等宽齐线），支持「Aa」调整字号（15–26）与纸感 / 白色 / 夜间主题；正文由三联生活网官方文章接口加载，不跳转浏览器（官方对非订阅用户仅返回试读段落，文末会作提示）。
- **企业证书自签**：已配置 `ExportOptions.plist`（`enterprise` 分发模式）及 `NSAllowsArbitraryLoads`，方便直接连接自定义数据源并打包 `.ipa`。

## 目录结构
- `LifeweekReader/LifeweekReaderApp.swift`：应用入口
- `LifeweekReader/Models/MagazineModels.swift`：期数与目录数据模型
- `LifeweekReader/Services/LifeweekService.swift`：实时拉取最新一期服务（含示例数据）
- `LifeweekReader/Services/CoverImageCatalog.swift`：2025–2026 年 104 期官方封面图目录
- `LifeweekReader/Services/OnlineIssueSearchService.swift`：1995–2026 年三联生活网官方期刊库联网检索
- `LifeweekReader/Services/OfficialCatalogStore.swift`：1995–2026 年官方目录读取
- `LifeweekReader/Resources/OfficialIssueCatalogs.json`：1995–2026 年 1415 期官方栏目目录数据（含文章 ID）
- `LifeweekReader/Services/ArticleReaderService.swift`：官方文章正文加载
- `LifeweekReader/Views/ArticleReaderView.swift`：Apple Books 风格 App 内阅读页
- `LifeweekReader/Views/CoverGridView.swift`：封面网格与搜索页面
- `LifeweekReader/Views/IssueDetailView.swift`：单期目录详情页
- `project.yml`：XcodeGen 项目配置文件（目标 iOS 27.0）
- `ExportOptions.plist`：企业证书打包配置

## 在 macOS 上构建与企业自签安装
1. 安装 Xcode（含 iOS 27.3 SDK）及 XcodeGen（`brew install xcodegen`）。
2. 在项目根目录运行：
   ```bash
   xcodegen generate
   ```
3. 打开生成的 `LifeweekReader.xcodeproj`，在 **Signing & Capabilities** 中选择你的企业开发者账号（Team）并修改 `Bundle Identifier`。
4. 修改 `LifeweekService.swift` 中的 `feedURL` 为你的实际周刊 JSON 接口地址。
5. 使用 Xcode `Product -> Archive` 配合 `ExportOptions.plist` 导出企业自签 `.ipa` 安装包。
