import AppKit
import MetricKit

/// Copy this file into the app target. The host supplies its own consent UI,
/// network configuration, public counter URL and a fixed feature enum.
@MainActor final class Insights {
    private let defaults: UserDefaults
    private let firstKey: String
    private let endpoint: URL
    private let product: String
    private let version: String
    private let system: Int
    private let receive: ((URLRequest) -> Void)?
    private let online: () -> Bool
    private let configuration: () -> URLSessionConfiguration
    private var session: URLSession?
    private var diagnostics: InsightDiagnostics?
    private var presenting = false
    static let preference = "usageCounts.v2.enabled"
    private let consentDate = "usageCounts.v2.since"
    private let lastKey = "usageCounts.lastDay"
    private let legacyKey = "usageCounts.enabled"

    init(defaults: UserDefaults, product: String, productID: String, firstKey: String,
         online: @escaping () -> Bool, configuration: @escaping () -> URLSessionConfiguration,
         receive: ((URLRequest) -> Void)? = nil) {
        self.defaults = defaults
        self.product = product
        self.firstKey = firstKey
        self.online = online
        self.configuration = configuration
        self.receive = receive
        endpoint = URL(string: "https://products-insights.pages.dev/count/" + productID + "/")!
        version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
        system = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    }

    var enabled: Bool { defaults.bool(forKey: Self.preference) }
    var needsConsent: Bool {
        if defaults.object(forKey: Self.preference) != nil { return false }
        // An explicit no in an older release is final. A previous yes covered fewer events.
        return defaults.object(forKey: legacyKey) == nil || defaults.bool(forKey: legacyKey)
    }

    func ask(title: String, message: String, decline: String, accept: String, choose: @escaping (Bool) -> Void) {
        guard needsConsent, !presenting, NSApp.isActive, Bundle.main.bundleURL.pathExtension == "app",
              let window = NSApp.mainWindow, window.isVisible, window.attachedSheet == nil,
              NSApp.modalWindow == nil else { return }
        presenting = true
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: decline).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: accept).keyEquivalent = ""
        alert.beginSheetModal(for: window) { [weak self] result in
            guard let self else { return }
            self.presenting = false
            if self.needsConsent { choose(result == .alertSecondButtonReturn) }
        }
    }

    func setEnabled(_ value: Bool, now: Date) {
        if value && !enabled { defaults.set(now, forKey: consentDate) }
        defaults.set(value, forKey: Self.preference)
        // A downgrade must never turn reporting back on.
        defaults.set(false, forKey: legacyKey)
        if !value { defaults.removeObject(forKey: consentDate) }
        activate(now: now)
    }

    private var allowed: Bool {
        enabled && online() && (receive != nil || Bundle.main.bundleURL.pathExtension == "app")
    }

    func activate(now: Date = Date()) {
        guard allowed else {
            session?.invalidateAndCancel()
            session = nil
            if let diagnostics { MXMetricManager.shared.remove(diagnostics) }
            diagnostics = nil
            return
        }
        if receive == nil && diagnostics == nil {
            let observer = InsightDiagnostics()
            observer.report = { [weak self] begin, end, crashes, hangs in
                self?.diagnose(begin: begin, end: end, crashes: crashes, hangs: hangs)
            }
            diagnostics = observer
            MXMetricManager.shared.add(observer)
        }
        if let event = daily(now) { send(event) }
    }

    private func utc(_ date: Date) -> Int { Int(floor(date.timeIntervalSince1970 / 86400)) }

    private func daily(_ now: Date) -> String? {
        let day = utc(now)
        let last = defaults.object(forKey: lastKey) as? Int
        if let last, last >= day { return nil }
        let start = defaults.object(forKey: firstKey) as? Int
        let age = day - (start ?? day)
        var milestone = "active"
        if start == nil {
            defaults.set(day, forKey: firstKey)
            defaults.set(true, forKey: "usageCounts.v2.cohort")
            milestone = "first"
        } else if [7,30].contains(age) ||
                    ([1,3,14].contains(age) && defaults.bool(forKey: "usageCounts.v2.cohort")) {
            milestone = "return" + String(age)
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let month = calendar.dateComponents([.year,.month], from: now)
        let stamp = month.year! * 12 + month.month!
        // 1970-01-01 was Thursday. Weeks begin on Monday, in UTC.
        let week = (day + 3) / 7
        let flags = (defaults.integer(forKey: "usageCounts.v2.week") == week ? 0 : 1)
            + (defaults.integer(forKey: "usageCounts.v2.month") == stamp ? 0 : 2)
        defaults.set(week, forKey: "usageCounts.v2.week")
        defaults.set(stamp, forKey: "usageCounts.v2.month")
        defaults.set(day, forKey: lastKey)
        return "day-\(milestone)-\(flags)-\(version)-\(system)"
    }

    // At most 100 outcomes per feature and UTC day. No retry, payload or identifiers.
    func use(_ name: String, success: Bool? = nil, core: Bool = false, now: Date = Date()) {
        guard allowed else { return }
        activate(now: now)
        let key = "usageCounts.v2." + name
        let today = utc(now)
        guard today == defaults.integer(forKey: lastKey) else { return }
        let count = defaults.integer(forKey: key + ".day") == today ? defaults.integer(forKey: key + ".n") : 0
        guard count < 100 else { return }
        let result = success.map { $0 ? "ok" : "fail" } ?? "open"
        var frequency = count == 0 ? "day" : "repeat"
        if core && success != false && !defaults.bool(forKey: key + ".done") {
            defaults.set(true, forKey: key + ".done")
            frequency = count == 0 ? "first" : "success"
        }
        defaults.set(today, forKey: key + ".day")
        defaults.set(count + 1, forKey: key + ".n")
        send("use-\(name)-\(result)-\(frequency)")
    }

    func diagnose(begin: Date, end: Date, crashes: Int, hangs: Int) {
        guard allowed, let since = defaults.object(forKey: consentDate) as? Date,
              begin >= since, end > begin,
              end.timeIntervalSince1970 > defaults.double(forKey: "usageCounts.v2.diagnostic") else { return }
        defaults.set(end.timeIntervalSince1970, forKey: "usageCounts.v2.diagnostic")
        for _ in 0..<min(crashes,100) { send("crash") }
        for _ in 0..<min(hangs,100) { send("hang") }
    }

    private func send(_ event: String) {
        var request = URLRequest(url: endpoint.appendingPathComponent("v2-" + event), timeoutInterval: 5)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue(product, forHTTPHeaderField: "User-Agent")
        if let receive { receive(request); return }
        if session == nil {
            let config = configuration()
            config.httpCookieStorage = nil
            config.httpShouldSetCookies = false
            config.urlCredentialStorage = nil
            config.urlCache = nil
            config.timeoutIntervalForResource = 8
            session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        }
        session?.dataTask(with: request).resume()
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                     willPerformHTTPRedirection response: HTTPURLResponse,
                                     newRequest request: URLRequest,
                                     completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}

private final class InsightDiagnostics: NSObject, MXMetricManagerSubscriber {
    @MainActor var report: ((Date, Date, Int, Int) -> Void)?
    nonisolated func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for item in payloads.sorted(by: { $0.timeStampEnd < $1.timeStampEnd }) {
            let begin = item.timeStampBegin, end = item.timeStampEnd
            let crashes = item.crashDiagnostics?.count ?? 0
            let hangs = item.hangDiagnostics?.count ?? 0
            Task { @MainActor [weak self] in self?.report?(begin, end, crashes, hangs) }
        }
    }
}
