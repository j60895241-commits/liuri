import SwiftUI
import Darwin

@main
struct DailyFortuneApp: App {
    private let data = FortuneAppData.shared

    init() {
        // 无头自检：直接执行 app 二进制并带 --selftest 时，只打印数据加载结果后退出。
        if CommandLine.arguments.contains("--selftest") {
            let today = data.day(on: Date())
            print("days=\(data.days.count) months=\(data.months.count) years=\(data.years.count) advice=\(data.advice.count) dimensions=\(data.dimensions.count)")
            if let today {
                print("today=\(today.date) ganzhi=\(today.ganzhi) score=\(today.score) level=\(today.level) tag=\(today.tag)")
                print("todayUseGod=\(today.useGodLabel ?? "-")")
                print("todayHidden=\(today.hiddenLabel.isEmpty ? "-" : today.hiddenLabel)")
                let missingHidden = data.days.filter { ($0.hidden?.isEmpty ?? true) }.count
                print("hiddenCoverage missing=\(missingHidden) total=\(data.days.count)")
                let useGodStates = Set(data.days.compactMap { $0.useGodState }.filter { !$0.isEmpty })
                print("useGodStates=\(useGodStates.sorted().joined(separator: ","))")
                let upcoming = data.upcoming(after: today, count: 7)
                print("week=\(upcoming.count) first=\(upcoming.first?.date ?? "-") last=\(upcoming.last?.date ?? "-") trend=\(FortuneTrend.headline(upcoming))")

                // 明日预览 + 单日详情的数据覆盖：卡片亮句、advice、四维、流月、流年都必须可解析。
                if let tomorrow = data.previewDay(after: today) {
                    let tomorrowDimensions = data.dimensions(for: tomorrow)
                    let spotlight = FortuneDimensionSpotlight.pick(from: tomorrowDimensions)
                    let tomorrowMonth = data.month(for: tomorrow)
                    let tomorrowYear = FortuneDate.date(from: tomorrow.date).flatMap { data.year(on: $0) }
                    print("tomorrow=\(tomorrow.date) ganzhi=\(tomorrow.ganzhi) score=\(tomorrow.score) level=\(tomorrow.level)")
                    print("tomorrowSpotlight=\(spotlight.map { "\($0.label)：\($0.text)" } ?? "<none>")")
                    print("tomorrowDetail advice=\(data.advice(for: tomorrow) != nil) dimensions=\(tomorrowDimensions != nil) month=\(tomorrowMonth?.monthGz ?? "-") year=\(tomorrowYear?.yearGz ?? "-")")
                } else {
                    print("tomorrow=<none> preview=暂无")
                }

                // 边界探针：数据倒数第二天时，明天正好是最后一天，预览应显示暂无。
                if let lastDay = data.days.last, let beforeLast = data.days.dropLast().last {
                    let boundaryPreview = data.previewDay(after: beforeLast)
                    print("previewBoundary last=\(lastDay.date) beforeLast=\(beforeLast.date) preview=\(boundaryPreview == nil ? "暂无" : "有")")
                }

                let weekDetailComplete = upcoming.allSatisfy { day in
                    data.advice(for: day) != nil
                        && data.dimensions(for: day) != nil
                        && data.month(for: day) != nil
                        && !(day.hidden?.isEmpty ?? true)
                        && FortuneDate.date(from: day.date).flatMap { data.year(on: $0) } != nil
                }
                print("detailCoverage week=\(upcoming.count) complete=\(weekDetailComplete)")
            } else {
                print("today=<none>")
            }
            if let dims = data.dimensions(for: today) {
                let career = dims.career.prefix(14)
                let love = dims.love.prefix(14)
                print("todayDimensions career=\(career)… love=\(love)…")
            } else {
                print("todayDimensions=<none>")
            }
            if let month = data.month(for: today) {
                print("month=\(month.key) \(month.start)~\(month.end) avg=\(month.avgScore) level=\(month.level) days=\(month.days) good=\(month.goodDays.count) bad=\(month.badDays.count)")
                print("monthDimensions career=\(month.dimensions.career.prefix(14))… money=\(month.dimensions.money.prefix(14))…")
            }
            // 同干支月跨年消歧探针：2031-11 的己亥、2031-12 的庚子应各命中辛亥年记录，
            // 而不是 2026 的丙午-己亥 / 丙午-庚子。
            for probeKey in ["2031-11-10", "2031-12-10"] {
                if let probeDate = FortuneDate.date(from: probeKey),
                   let probeDay = data.day(on: probeDate),
                   let probeMonth = data.month(for: probeDay) {
                    print("dupProbe=\(probeDay.date) month_gz=\(probeDay.monthGz) -> \(probeMonth.key) \(probeMonth.start)~\(probeMonth.end) avg=\(probeMonth.avgScore)")
                }
            }
            if let year = data.year(on: Date()) {
                print("year=\(year.yearGz) avg=\(year.avgScore) level=\(year.level)")
                print("yearDimensions health=\(year.dimensions.health.prefix(14))… love=\(year.dimensions.love.prefix(14))…")
            }
            exit(0)
        }
    }

    var body: some Scene {
        Window("流日", id: "main") {
            ContentView(data: data)
                .frame(width: 400, height: 760)
                .background(FortuneTheme.background)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 400, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
