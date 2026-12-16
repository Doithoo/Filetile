import Foundation

/// Local dates only. Each activation can contribute at most one fixed event per UTC day.
@MainActor
final class UsageCounts {
    static let shared = UsageCounts()
    static let preference = "usageCounts.enabled"
    private let startKey = "usageCounts.startDay"
    private let lastKey = "usageCounts.lastDay"
    private let defaults: UserDefaults
    private var session: URLSession?
    private let send: ((URLRequest) -> Void)?

    init(defaults: UserDefaults = .standard, send: ((URLRequest) -> Void)? = nil) {
        self.defaults = defaults
        self.send = send
    }

    func setEnabled(_ enabled: Bool, now: Date = Date()) {
        defaults.set(enabled, forKey: Self.preference)
        if enabled {
            recordActivation(now: now)
        } else {
            session?.invalidateAndCancel()
            session = nil
            // Keep the local day markers so toggling never double-counts an opt-in.
        }
    }

    func recordActivation(now: Date = Date()) {
        guard defaults.bool(forKey: Self.preference) else { return }
        let today = Int(floor(now.timeIntervalSince1970 / 86400))
        if let last = defaults.object(forKey: lastKey) as? Int, last >= today { return }

        let start = defaults.object(forKey: startKey) as? Int ?? today
        let event: String
        switch today - start {
        case 0: event = "first"
        case 7: event = "return7"
        case 30: event = "return30"
        default: event = "active"
        }
        guard let url = URL(string: "https://filetile-counts.pages.dev/" + event) else { return }
        defaults.set(start, forKey: startKey)
        defaults.set(today, forKey: lastKey)
        var request = URLRequest(url: url, timeoutInterval: 5)
        request.httpMethod = "POST"
        request.setValue("Filetile", forHTTPHeaderField: "User-Agent")
        if let send { send(request); return }
        if session == nil {
            let config = URLSessionConfiguration.ephemeral
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.urlCache = nil
            session = URLSession(configuration: config)
        }
        session?.dataTask(with: request).resume()
    }
}
