import Foundation

@MainActor final class UsageCounts {
    static let shared = UsageCounts()
    static let preference = Insights.preference
    private let insights: Insights
    enum Action: String { case panes, stack, preview, folders, cleanup, rename, server, update }

    init(defaults: UserDefaults = .standard, send: ((URLRequest) -> Void)? = nil) {
        insights = Insights(defaults: defaults, product: "Filetile", productID: "filetile",
                            firstKey: "usageCounts.startDay", online: { true },
                            configuration: { .ephemeral }, receive: send)
    }

    static var explanation: String {
        L10n.tr("Off by default. Share activity, returns, app and macOS versions, feature use, operation and update results, and crash and hang counts with the developer via Cloudflare. No names, paths, addresses, logs or device IDs. Change this anytime in Settings → Privacy & Access.")
    }

    func ask() {
        guard !GettingStarted.shared.welcomePending, GettingStarted.shared.window == nil else { return }
        insights.ask(title: L10n.tr("Share anonymous usage counts"), message: Self.explanation,
                     decline: L10n.tr("Do Not Share"), accept: L10n.tr("Allow Sharing")) {
            self.setEnabled($0)
        }
    }

    func setEnabled(_ enabled: Bool, now: Date = Date()) { insights.setEnabled(enabled, now: now) }
    func recordActivation(now: Date = Date()) { insights.activate(now: now) }
    func use(_ action: Action, success: Bool? = nil) {
        insights.use(action.rawValue, success: success, core: action == .panes)
    }
}
