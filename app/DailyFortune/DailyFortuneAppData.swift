import Foundation

// MARK: - 四维（事业 / 财运 / 健康 / 感情）

/// 日 / 月 / 年共用的四维文本。
struct FortuneDimensions: Codable, Hashable {
    let career: String
    let money: String
    let health: String
    let love: String

    static let empty = FortuneDimensions(career: "", money: "", health: "", love: "")

    var isEmpty: Bool {
        [career, money, health, love].allSatisfy {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

// MARK: - 月运 / 年运

struct FortuneMonth: Codable, Identifiable, Hashable {
    /// 「年-月」双键，例如 丙午-己亥；同干支月跨年时用于消歧。
    let key: String
    let monthGz: String
    let yearGz: String
    let start: String
    let end: String
    let days: Int
    let goodDays: [String]
    let badDays: [String]
    let avgScore: Double
    let level: String
    let summary: String
    let dimensions: FortuneDimensions

    var id: String { key }
    var avgScoreText: String { String(format: "%.2f", avgScore) }

    enum CodingKeys: String, CodingKey {
        case key
        case monthGz = "month_gz"
        case yearGz = "year_gz"
        case start, end, days
        case goodDays = "good_days"
        case badDays = "bad_days"
        case avgScore = "avg_score"
        case level, summary, dimensions
    }
}

struct FortuneYear: Codable, Identifiable, Hashable {
    let yearGz: String
    let start: String
    let end: String
    let avgScore: Double
    let level: String
    let goodCount: Int
    let badCount: Int
    let yearRelations: [String]
    let luckCycles: [String]
    let summary: String
    let dimensions: FortuneDimensions

    var id: String { yearGz }
    var avgScoreText: String { String(format: "%.2f", avgScore) }

    enum CodingKeys: String, CodingKey {
        case yearGz = "year_gz"
        case start, end
        case avgScore = "avg_score"
        case level
        case goodCount = "good_count"
        case badCount = "bad_count"
        case yearRelations = "year_relations"
        case luckCycles = "luck_cycles"
        case summary, dimensions
    }
}

/// bundle 里的月度/年度汇总。只保留月/年字段，本机档案不参与编码、不进入 App / Widget 包。
struct MonthlyYearlyBundle: Codable {
    let months: [FortuneMonth]
    let years: [FortuneYear]
}

// MARK: - 容器 App 数据

struct FortuneAppData {
    let days: [FortuneDay]
    let months: [FortuneMonth]
    let years: [FortuneYear]
    let advice: [String: String]
    let dimensions: [String: FortuneDimensions]

    static let shared = FortuneAppData.load()

    static func load() -> FortuneAppData {
        let days = FortuneDataStore.loadDays()

        let bundle: MonthlyYearlyBundle? = {
            guard let url = Bundle.main.url(forResource: "monthly_yearly", withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(MonthlyYearlyBundle.self, from: data)
        }()

        let advice: [String: String] = {
            guard let url = Bundle.main.url(forResource: "fortune_advice", withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return [:] }
            return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
        }()

        // 四维文本单独一份，只给容器 App 读取；Widget 不加载。
        let dimensions: [String: FortuneDimensions] = {
            guard let url = Bundle.main.url(forResource: "fortune_dimensions", withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return [:] }
            return (try? JSONDecoder().decode([String: FortuneDimensions].self, from: data)) ?? [:]
        }()

        return FortuneAppData(
            days: days,
            months: bundle?.months ?? [],
            years: bundle?.years ?? [],
            advice: advice,
            dimensions: dimensions
        )
    }

    func day(on date: Date) -> FortuneDay? {
        let key = FortuneDate.key(from: date)
        return days.first { $0.date == key }
    }

    /// 从指定日期的下一天开始，取未来 count 天（不含当天）。
    func upcoming(after day: FortuneDay?, count: Int = 7) -> [FortuneDay] {
        guard let day,
              let index = days.firstIndex(where: { $0.date == day.date }) else { return [] }
        let start = index + 1
        guard start < days.count else { return [] }
        return Array(days[start..<min(start + count, days.count)])
    }

    /// 明日预览：取今天之后的第一天。
    /// 按需求，若明天正好是全量数据的最后一天，预览显示「暂无」，不让边界日当作可持续的未来参照。
    func previewDay(after day: FortuneDay?) -> FortuneDay? {
        guard let next = upcoming(after: day, count: 1).first else { return nil }
        return next.date == days.last?.date ? nil : next
    }

    /// 按日期区间取流日，用于本月 / 本年的走势分段。
    func days(from start: String, through end: String) -> [FortuneDay] {
        days.filter { $0.date >= start && $0.date <= end }
    }

    /// 本月匹配：优先按日期区间 start <= day <= end；
    /// 区间异常或缺失时，回退到 (year_gz, month_gz) 双键。
    func month(for day: FortuneDay?) -> FortuneMonth? {
        guard let day else { return nil }

        if let byRange = months.first(where: { $0.start <= day.date && day.date <= $0.end }) {
            return byRange
        }

        guard let date = FortuneDate.date(from: day.date),
              let flowYear = year(on: date) else { return nil }
        let doubleKey = "\(flowYear.yearGz)-\(day.monthGz)"
        return months.first { $0.key == doubleKey }
    }

    func year(on date: Date) -> FortuneYear? {
        let key = FortuneDate.key(from: date)
        return years.first { $0.start <= key && key <= $0.end }
    }

    func advice(for day: FortuneDay?) -> String? {
        guard let day else { return nil }
        let text = advice[day.date]
        return (text?.isEmpty ?? true) ? nil : text
    }

    /// 按日期取今日四维；当天没有数据时返回 nil，界面走占位。
    func dimensions(for day: FortuneDay?) -> FortuneDimensions? {
        guard let day, let value = dimensions[day.date], !value.isEmpty else { return nil }
        return value
    }
}
