import Foundation

/// An opt-in release-optimized probe. All files live in a disposable directory.
@main
struct BrowsingBenchmark {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("Filetile-benchmark-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        var folders: [URL] = []
        for i in 0..<5000 {
            if i % 80 == 0 {
                let folder = root.appendingPathComponent("目录-\(i)", isDirectory: true)
                try fm.createDirectory(at: folder, withIntermediateDirectories: false)
                folders.append(folder)
            } else {
                try Data().write(to: root.appendingPathComponent("File-\(i).txt"))
            }
        }
        let pane = PaneModel(url: root)
        let labels = ["read_5000", "sort_5000", "prepare_63_sibling_folders", "filter_per_item_5000",
                      "filter_prepared_5000", "sort_modified_5000", "app_request_100", "filter_and_clear_5000"]
        var samples = Array(repeating: [Double](), count: labels.count)
        let byName = pane.sortOrder
        let criteria = SearchCriteria(extensions: ".txt，md, pdf", days: 7)
        let now = Date()
        func timed(_ action: () throws -> Void) rethrows -> Double {
            let start = DispatchTime.now().uptimeNanoseconds
            try action()
            return Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        }
        for trial in 0...5 {
            try autoreleasepool {
                var items: [FileItem] = []
                let read = try timed { items = try PaneModel.readDirectory(root, hidden: false) }
                pane.items = items
                let sort = timed { precondition(pane.sortedItems.count == 5000) }
                let select = timed { precondition(FileOperationSafety.topLevel(folders).count == folders.count) }
                let perItem = timed {
                    precondition(items.filter { criteria.matches($0, name: "File", now: now) }.count == 5000 - folders.count)
                }
                let prepared = timed {
                    let matcher = criteria.matcher(name: "File", now: now)
                    precondition(items.filter { matcher.matches($0) }.count == 5000 - folders.count)
                }
                let requests = timed {
                    for _ in 0..<100 { precondition(pane.applicationSizeRequest == nil) }
                }
                let changeFilter = timed {
                    pane.filter = "目录"
                    precondition(pane.sortedItems.count == folders.count)
                    pane.filter = ""
                    precondition(pane.sortedItems.count == 5000)
                }
                pane.sortOrder = [KeyPathComparator(\FileItem.modified, order: .reverse)]
                let modified = timed { precondition(pane.sortedItems.count == 5000) }
                pane.sortOrder = byName
                if trial > 0 {
                    for (i, ms) in [read, sort, select, perItem, prepared, modified, requests, changeFilter].enumerated() { samples[i].append(ms) }
                }
            }
        }
        for (label, values) in zip(labels, samples) {
            print("\(label) median_ms=\(String(format: "%.2f", values.sorted()[2])) samples_ms=\(values.map { String(format: "%.2f", $0) }.joined(separator: ","))")
        }
        precondition(pane.sortedItems.count == 5000)
        let cached = timed {
            for _ in 0..<10000 { precondition(pane.sortedItems.count == 5000) }
        }
        print("cached_reads_10000 total_ms=\(String(format: "%.2f", cached))")
        if CommandLine.arguments.contains("--stress") {
            for pass in 1...100 {
                try autoreleasepool {
                    pane.items = try PaneModel.readDirectory(root, hidden: false)
                    precondition(pane.sortedItems.count == 5000)
                    pane.filter = "目录"
                    precondition(pane.sortedItems.count == folders.count)
                    pane.filter = ""
                }
                if pass.isMultiple(of: 20) {
                    var info = mach_task_basic_info()
                    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
                    let status = withUnsafeMutablePointer(to: &info) {
                        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
                        }
                    }
                    precondition(status == KERN_SUCCESS)
                    print("stress_pass=\(pass) resident_bytes=\(info.resident_size)")
                }
            }
        }
    }
}
