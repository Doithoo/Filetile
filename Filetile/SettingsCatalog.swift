import SwiftUI

extension SettingsView {
    enum Page: String, CaseIterable, Identifiable {
        case general = "General", appearance = "Appearance", browsing = "Browsing"
        case window = "Window & Toolbar", access = "Folder Access", updates = "Updates"

        var id: Self { self }
        static func restored(_ value: String?) -> Self {
            if value == "About" { return .updates }
            return value.flatMap(Self.init(rawValue:)) ?? .general
        }

        var titleKey: String {
            switch self {
            case .access: "Privacy & Access"
            case .updates: "About & Updates"
            default: rawValue
            }
        }
        var title: String { L10n.key(titleKey) }

        var icon: (symbol: String, color: Color) {
            switch self {
            case .general: ("gearshape.fill", .gray)
            case .appearance: ("circle.lefthalf.filled", .indigo)
            case .browsing: ("folder.fill", .blue)
            case .window: ("macwindow", .teal)
            case .access: ("hand.raised.fill", .red)
            case .updates: ("arrow.down.circle.fill", .green)
            }
        }

        /// The same controls and order are used when filtering across categories.
        var groups: [SettingGroup] {
            switch self {
            case .general: [
                SettingGroup([.language, .login, .tips]),
                SettingGroup([.folder, .layout], heading: L10n.tr("New windows"),
                             note: L10n.tr("Restored windows keep their folders and pane layout."))
            ]
            case .appearance: [
                SettingGroup([.theme, .accent]),
                SettingGroup([.text, .rowHeight, .iconSize, .stripes], heading: L10n.tr("Size and spacing"))
            ]
            case .browsing: [
                SettingGroup([.hidden, .extensions, .thumbnails]),
                SettingGroup([.foldersFirst, .sizes], heading: L10n.tr("Folders"))
            ]
            case .window: [
                SettingGroup([.sidebar, .stack, .airDrop, .info, .status]),
                SettingGroup([.labels, .customize], heading: L10n.tr("Toolbar"))
            ]
            case .access: [SettingGroup([.disk]), SettingGroup([.counts])]
            case .updates: [SettingGroup([.version, .automatic]), SettingGroup([.notes, .project, .review])]
            }
        }
    }

    struct SettingGroup: Identifiable {
        let items: [Item]
        let heading: String?
        let note: String?
        var id: Item { items[0] }

        init(_ items: [Item], heading: String? = nil, note: String? = nil) {
            self.items = items
            self.heading = heading
            self.note = note
        }
    }

    enum Item: String, CaseIterable, Identifiable {
        case language = "Interface language", login = "Launch at login"
        case tips = "Show tips while working"
        case folder = "Starting folder", layout = "Pane layout"
        case theme = "Appearance", accent = "Accent colour", text = "Text size"
        case rowHeight = "List row height", iconSize = "Grid icon size", stripes = "Striped rows"
        case hidden = "Show hidden files", extensions = "Show file extensions", thumbnails = "Show file thumbnails"
        case foldersFirst = "Keep folders on top", sizes = "Calculate all folder sizes"
        case sidebar = "Show sidebar", stack = "Show Drop Stack in sidebar", info = "Show info panel"
        case airDrop = "Show AirDrop in sidebar"
        case status = "Show status bar", labels = "Show labels", customize = "Customize Toolbar…"
        case disk = "Full Disk Access", counts = "Share anonymous usage counts"
        case version = "Check for updates…", automatic = "Automatically check for and install updates"
        case notes = "Release notes", project = "Project on GitHub", review = "Review Filetile…"

        var id: Self { self }
        var title: String { L10n.key(rawValue) }
        private var keywords: String {
            switch self {
            case .language: "English Chinese system 中文 英文 简体中文 英语 跟随系统"
            case .login: "startup start automatically 启动 自启 开机 登录"
            case .tips: "tutorial getting started onboarding hints 新手 引导 快速上手 提示"
            case .folder: "new windows startup home default folder 新建窗口 新窗口 启动 默认目录 主文件夹 路径"
            case .layout: "new windows single dual two panes split 新建窗口 新窗口 单窗格 双窗格 分屏 分割 布局"
            case .theme: "dark light mode auto system 深色 浅色 夜间 暗色 主题 跟随系统"
            case .accent: "color tint highlight blue purple pink red orange green grey gray 颜色 高亮 主题色 蓝色 紫色 粉色 红色 橙色 绿色 灰色"
            case .text: "font scale zoom 字体 字号 缩放 文字大小"
            case .rowHeight: "spacing density list icons list icon size 间距 密度 列表图标大小 列表视图"
            case .iconSize: "icon view grid 图标视图 图标大小 网格"
            case .stripes: "zebra stripes rows colors alternating row colours 斑马纹 条纹 行背景 交替显示行背景色"
            case .hidden: "invisible 隐藏文件"
            case .extensions: "suffix filename 后缀 扩展名"
            case .thumbnails: "preview quick look 预览 缩略图"
            case .foldersFirst: "sort order 排序 置顶"
            case .sizes: "disk space 计算大小 容量"
            case .sidebar: "left side bar 左侧栏 边栏"
            case .stack: "dropstack shelf 暂存 拖放"
            case .airDrop: "air drop nearby devices sharing 隔空投送 附近设备 共享"
            case .info: "inspector right sidebar 右侧栏 详情 简介"
            case .status: "capacity item count free space available 项目数量 可用空间 总容量 底部"
            case .labels: "toolbar captions text 工具栏文字 标签"
            case .customize: "buttons icons groups grouping 工具栏 按钮 图标 分组 组合"
            case .disk: "folder access permissions trash 权限 访问 文件夹 废纸篓 硬盘 磁盘"
            case .counts: "statistics telemetry analytics Cloudflare 隐私 数据 统计 匿名"
            case .version: "Filetile version software update 版本 升级 检查更新"
            case .automatic: "automatic download 自动更新 升级 下载"
            case .notes: "changelog changes 更新日志 新功能"
            case .project: "source code repository 开源 仓库"
            case .review: "feedback 评价 反馈"
            }
        }

        // Index both languages once. Only static labels are searchable, never user paths.
        private static let index: [Item: String] = {
            let zh = L10n.resourceBundle(for: "zh-Hans")
            func labels(_ key: String) -> String {
                key + " " + (zh?.localizedString(forKey: key, value: nil, table: nil) ?? "")
            }
            var entries = [Item: String]()
            for page in Page.allCases {
                let category = labels(page.titleKey)
                for group in page.groups {
                    for item in group.items {
                        entries[item] = [category, labels(item.rawValue), item.keywords].joined(separator: " ")
                    }
                }
            }
            return entries
        }()

        static func results(for query: String) -> [SettingGroup] {
            let terms = query.split(whereSeparator: \.isWhitespace)
            guard !terms.isEmpty else { return [] }
            // Preserve the preview group so it never crowds out the theme picker or accent colours.
            return Page.allCases.flatMap { page in
                var matches: [SettingGroup] = []
                for group in page.groups {
                    let items = group.items.filter { item in
                        let text = index[item] ?? ""
                        return terms.allSatisfy { text.localizedStandardContains(String($0)) }
                    }
                    if !items.isEmpty {
                        matches.append(SettingGroup(items, heading: matches.isEmpty ? page.title : group.heading))
                    }
                }
                return matches
            }
        }
    }
}
