# 三联生活周刊封面与目录阅读器 (iOS SDK 27.3)

## 功能特性
- **封面墙**：自适应网格展示每期《三联生活周刊》封面、期号、出版日期与主标题，最新一期带有「最新」角标。
- **实时更新**：支持下拉刷新、右上角手动刷新及启动自动拉取最新一期数据。
- **全局搜索**：支持按期号、封面标题、副标题、目录文章标题、作者或栏目进行实时搜索。
- **目录详情**：点击任意一期封面，即可查看高清封面信息与按栏目分组的完整目录（含页码、作者与摘要）。
- **企业证书自签**：已配置 `ExportOptions.plist`（`enterprise` 分发模式）及 `NSAllowsArbitraryLoads`，方便直接连接自定义数据源并打包 `.ipa`。

## 目录结构
- `LifeweekReader/LifeweekReaderApp.swift`：应用入口
- `LifeweekReader/Models/MagazineModels.swift`：期数与目录数据模型
- `LifeweekReader/Services/LifeweekService.swift`：实时拉取最新一期服务（含示例数据）
- `LifeweekReader/Views/CoverGridView.swift`：封面网格与搜索页面
- `LifeweekReader/Views/IssueDetailView.swift`：单期目录详情页
- `project.yml`：XcodeGen 项目配置文件（目标 iOS 27.3）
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
