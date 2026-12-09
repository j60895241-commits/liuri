import Foundation
import Combine
import Darwin

// MARK: - 一条反馈

/// App 里的「准 / 不准」反馈。字段与 `feedback.jsonl` 的一行一一对应：
/// `date, ganzhi, level, score, use_god_state, verdict, created_at`。
struct FeedbackEntry: Codable, Identifiable, Hashable {
    let date: String
    let ganzhi: String
    let level: String
    let score: Double
    let useGodState: String?
    /// `准` 或 `不准`。
    let verdict: String
    /// ISO 8601（UTC），便于后续做时间序列校准。
    let createdAt: String

    var id: String { "\(date)|\(verdict)|\(createdAt)" }

    enum CodingKeys: String, CodingKey {
        case date, ganzhi, level, score, verdict
        case useGodState = "use_god_state"
        case createdAt = "created_at"
    }

    var isAccuracy: Bool { verdict == FeedbackStore.verdictYes }

    /// 「12月9日」；日期串坏了就原样显示。
    var monthDayLabel: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]) else { return date }
        return "\(month)月\(day)日"
    }

    var weekdayLabel: String {
        guard FortuneDate.date(from: date) != nil else { return "" }
        return "周" + FortuneDate.weekdayCharacters[FortuneDate.weekdayIndex(of: date)]
    }
}

// MARK: - 本机反馈存储

/// 反馈只写本机 JSONL，不发任何网络请求。
///
/// 文件位置（真实用户目录，沙箱内也指向这里）：
/// `~/Library/Application Support/Liuri/feedback.jsonl`
///
/// 取舍：每天保留一条「当前结论」。改选覆盖同一天的那一行，取消则删除该行；
/// 文件按 `created_at` 升序、一行一条 JSON。这样人工查看和后续校准都简单，
/// 也不会因反复点按把同一天堆成很多行。
final class FeedbackStore: ObservableObject {
    static let shared = FeedbackStore()

    static let verdictYes = "准"
    static let verdictNo = "不准"
    static let fileName = "feedback.jsonl"
    static let appDirectoryName = "Liuri"

    /// 最新的在前，方便 sheet 直接取前 30 条。
    @Published private(set) var entries: [FeedbackEntry] = []
    /// 最近一次读写失败的原因；成功时为 nil。界面用它做提示。
    @Published private(set) var lastError: String?

    /// 本机 JSONL 路径；`nil` 表示只存内存（预览出图 / 单元自检用）。
    let fileURL: URL?

    private let fileManager: FileManager
    private let now: () -> Date

    init(
        fileURL: URL? = FeedbackStore.defaultFileURL(),
        fileManager: FileManager = .default,
        now: @escaping () -> Date = Date.init,
        seed: [FeedbackEntry] = []
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.now = now
        if fileURL == nil {
            self.entries = FeedbackStore.sortedNewestFirst(seed)
        } else {
            load()
        }
    }

    // MARK: 位置

    /// `~/Library/Application Support/Liuri/feedback.jsonl`。
    ///
    /// 沙箱里的 `FileManager.homeDirectoryForCurrentUser` 会指向 App 容器，
    /// 这里通过 `getpwuid` 拿真实主目录；配合 entitlements 里的
    /// `temporary-exception.files.home-relative-path.read-write` 使用。
    static func defaultFileURL() -> URL? {
        guard let home = realHomeDirectory() else { return nil }
        return home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent(appDirectoryName, isDirectory: true)
            .appendingPathComponent(fileName)
    }

    private static func realHomeDirectory() -> URL? {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    /// 展示用的短路径，例如 `~/Library/Application Support/Liuri/feedback.jsonl`。
    /// 预览用内存 store 也显示默认位置，截图里不会出现「仅内存」这类调试字样。
    var displayPath: String {
        guard let fileURL = fileURL ?? FeedbackStore.defaultFileURL() else { return "~" }
        let home = FeedbackStore.realHomeDirectory()?.path ?? NSHomeDirectory()
        let path = fileURL.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    // MARK: 查询

    func verdict(for date: String) -> String? {
        entries.first { $0.date == date }?.verdict
    }

    func isSelected(_ verdict: String, for day: FortuneDay) -> Bool {
        self.verdict(for: day.date) == verdict
    }

    /// 最近 `limit` 条；默认 30。
    func recent(_ limit: Int = 30) -> [FeedbackEntry] {
        Array(entries.prefix(max(limit, 0)))
    }

    /// 已反馈的天数（每天一条）。
    var count: Int { entries.count }

    // MARK: 写入

    /// 点「准」/「不准」：同一天再点同一个按钮则取消，点另一个按钮则改选。
    func toggle(_ verdict: String, for day: FortuneDay) {
        let current = self.verdict(for: day.date)
        if current == verdict {
            setVerdict(nil, for: day)
        } else {
            setVerdict(verdict, for: day)
        }
    }

    /// 直接设置某天的结论；传 `nil` 取消。
    func setVerdict(_ verdict: String?, for day: FortuneDay) {
        var updated = entries.filter { $0.date != day.date }

        if let verdict, verdict == FeedbackStore.verdictYes || verdict == FeedbackStore.verdictNo {
            updated.append(
                FeedbackEntry(
                    date: day.date,
                    ganzhi: day.ganzhi,
                    level: day.level,
                    score: day.score,
                    useGodState: day.useGodState,
                    verdict: verdict,
                    createdAt: FeedbackEntry.iso.string(from: now())
                )
            )
        }

        entries = FeedbackStore.sortedNewestFirst(updated)
        persist()
    }

    // MARK: 读取 / 落盘

    func load() {
        guard let fileURL else { return }
        lastError = nil
        guard fileManager.fileExists(atPath: fileURL.path) else {
            entries = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoded = FeedbackStore.decodeJSONL(data)
            // 同一天只保留 created_at 最新的一条，兼容历史追加写法。
            var latestByDate: [String: FeedbackEntry] = [:]
            for entry in decoded {
                if let current = latestByDate[entry.date], current.createdAt >= entry.createdAt {
                    continue
                }
                latestByDate[entry.date] = entry
            }
            entries = FeedbackStore.sortedNewestFirst(Array(latestByDate.values))
        } catch {
            lastError = "读取反馈失败：\(error.localizedDescription)"
        }
    }

    private func persist() {
        guard let fileURL else { return }
        do {
            try fileManager.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = FeedbackStore.encodeJSONL(FeedbackStore.sortedOldestFirst(entries))
            try data.write(to: fileURL, options: .atomic)
            lastError = nil
        } catch {
            lastError = "保存反馈失败：\(error.localizedDescription)"
        }
    }

    // MARK: 导出

    /// 全部反馈，按 `created_at` 升序，一行一条 JSON。
    func exportData() -> Data {
        FeedbackStore.encodeJSONL(FeedbackStore.sortedOldestFirst(entries))
    }

    func export(to url: URL) throws {
        let data = exportData()
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    // MARK: 编解码

    static func encodeJSONL(_ entries: [FeedbackEntry]) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var data = Data()
        for entry in entries {
            guard let line = try? encoder.encode(entry) else { continue }
            data.append(line)
            data.append(0x0A)
        }
        return data
    }

    static func decodeJSONL(_ data: Data) -> [FeedbackEntry] {
        let decoder = JSONDecoder()
        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { line in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                return try? decoder.decode(FeedbackEntry.self, from: Data(trimmed.utf8))
            }
    }

    private static func sortedNewestFirst(_ entries: [FeedbackEntry]) -> [FeedbackEntry] {
        entries.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.createdAt > $1.createdAt
        }
    }

    private static func sortedOldestFirst(_ entries: [FeedbackEntry]) -> [FeedbackEntry] {
        entries.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.createdAt < $1.createdAt
        }
    }
}

extension FeedbackEntry {
    static let iso: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
}

// MARK: - 通知

extension Notification.Name {
    /// 菜单「反馈记录…」→ 首页打开反馈 sheet。
    static let liuriShowFeedback = Notification.Name("liuri.showFeedback")
}
