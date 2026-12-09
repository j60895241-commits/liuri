import Foundation

// MARK: - 日期工具

enum FortuneDate {
    static let weekdayCharacters = ["日", "一", "二", "三", "四", "五", "六"]

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.timeZone = TimeZone.current
        calendar.firstWeekday = 2
        return calendar
    }

    static func date(from key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        return calendar.date(from: components)
    }

    static func key(from date: Date) -> String {
        key(from: date, calendar: calendar)
    }

    /// 指定日历（用于自检里的固定时区）换算日期键。
    static func key(from date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 1970,
            components.month ?? 1,
            components.day ?? 1
        )
    }

    static func month(of key: String) -> Int? {
        let parts = key.split(separator: "-")
        guard parts.count >= 2 else { return nil }
        return Int(parts[1])
    }

    static func day(of key: String) -> Int? {
        let parts = key.split(separator: "-")
        guard parts.count == 3 else { return nil }
        return Int(parts[2])
    }

    static func weekdayIndex(of key: String) -> Int {
        guard let date = date(from: key) else { return 0 }
        let weekday = calendar.component(.weekday, from: date)
        return min(max(weekday - 1, 0), 6)
    }

    static func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }
}

// MARK: - 流日

/// 日支藏干及其相对日主的十神。
struct FortuneHidden: Codable, Hashable {
    let stem: String
    let tenGod: String

    enum CodingKeys: String, CodingKey {
        case stem
        case tenGod = "ten_god"
    }
}

struct FortuneDay: Codable, Identifiable, Hashable {
    let date: String
    let ganzhi: String
    let score: Double
    let level: String
    let tag: String
    let monthGz: String
    /// v3：当日用神状态（到位 / 受制 / 平）。旧数据或未配置用神时为空。
    var useGodState: String? = nil
    /// 日支藏干；旧数据没有该字段时为 nil。
    var hidden: [FortuneHidden]? = nil
    /// 日支与原局 / 流月 / 流年的刑冲合害标签，如「辰戌冲」「辰酉合·月令」。
    /// 通知用它识别「库动日」；旧数据没有该字段时为 nil。
    var relations: [String]? = nil

    var id: String { date }

    enum CodingKeys: String, CodingKey {
        case date, ganzhi, score, level, tag
        case monthGz = "month_gz"
        case useGodState = "use_god_state"
        case hidden
        case relations = "branch_relations"
    }

    var monthNumber: Int { FortuneDate.month(of: date) ?? 0 }
    var dayNumber: Int { FortuneDate.day(of: date) ?? 0 }
    var weekdayIndex: Int { FortuneDate.weekdayIndex(of: date) }
    var weekdayLabel: String { "星期" + FortuneDate.weekdayCharacters[weekdayIndex] }
    var weekdayShort: String { "周" + FortuneDate.weekdayCharacters[weekdayIndex] }
    var monthDayLabel: String { "\(monthNumber)月\(dayNumber)日" }
    var shortDateLabel: String { "\(monthNumber)/\(dayNumber)" }
    var dateLabel: String { "\(monthNumber)月\(dayNumber)日 · \(weekdayLabel)" }
    var scoreText: String { String(format: "%.1f", score) }

    /// 「用神到位 / 用神受制 / 用神平」；旧数据或未配置用神时为 nil。
    var useGodLabel: String? { FortuneUseGod.label(for: useGodState) }

    /// 「戊乙癸（比肩/正官/正财）」；没有藏干数据时为空串。
    var hiddenLabel: String {
        guard let hidden, !hidden.isEmpty else { return "" }
        let stems = hidden.map(\.stem).joined()
        let gods = hidden.map(\.tenGod).joined(separator: "/")
        return "\(stems)（\(gods)）"
    }
}

// MARK: - 数据加载（App 与 Widget 共用）

enum FortuneDataStore {
    /// 读取 bundle 内的精简流日 JSON。App 与 Widget 各带一份完全相同的文件。
    static func loadDays(resource: String = "fortune_data") -> [FortuneDay] {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let days = try? JSONDecoder().decode([FortuneDay].self, from: data) else {
            return []
        }
        return days
    }
}
