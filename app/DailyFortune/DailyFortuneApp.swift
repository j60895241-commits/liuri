import SwiftUI
import Darwin
import Foundation

@main
struct DailyFortuneApp: App {
    private let data = FortuneAppData.shared

    init() {
        // 反馈存储的无头自检：只写临时文件，验证 JSONL 字段、改选与取消。
        if CommandLine.arguments.contains("--feedback-selftest") {
            exit(Self.runFeedbackSelfTest() ? 0 : 1)
        }
        // 通知自检：只跑纯计算（预排条数 / 下一条 / 内容摘要），不申请权限、不发通知。
        if CommandLine.arguments.contains("--notify-selftest") {
            exit(NotificationSelfTest.run(data: data) ? 0 : 1)
        }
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
            // 反馈：只读地报告本机 JSONL 路径与已有条数，不写任何数据。
            print("feedbackPath=\(FeedbackStore.defaultFileURL()?.path ?? "-")")
            print("feedbackEntries=\(FeedbackStore.shared.count)")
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
            CommandGroup(after: .appInfo) {
                Button("反馈记录…") {
                    NotificationCenter.default.post(name: .liuriShowFeedback, object: nil)
                }
            }
        }
    }

    // MARK: - 反馈自检

    /// 用临时文件模拟「准 → 改选不准 → 取消 → 两条 → 导出 → 重启读取」，
    /// 验证 JSONL 字段与交互语义，不碰真实反馈文件。
    static func runFeedbackSelfTest() -> Bool {
        var ok = true
        func check(_ condition: Bool, _ message: String) {
            if condition {
                print("  ok   \(message)")
            } else {
                print("  FAIL \(message)")
                ok = false
            }
        }

        let fm = FileManager.default
        let dir = fm.temporaryDirectory
            .appendingPathComponent("liuri-feedback-selftest-\(UUID().uuidString)", isDirectory: true)
        let url = dir.appendingPathComponent("feedback.jsonl")
        defer { try? fm.removeItem(at: dir) }

        let store = FeedbackStore(fileURL: url)
        let day = FortuneDay(
            date: "2026-12-09", ganzhi: "丙午", score: 4.2, level: "顺遂",
            tag: "正官", monthGz: "庚子", useGodState: "到位", hidden: nil
        )
        let other = FortuneDay(
            date: "2026-12-10", ganzhi: "丁未", score: 2.8, level: "需蓄力",
            tag: "七杀", monthGz: "庚子", useGodState: "受制"
        )

        // 1. 点「准」
        store.toggle(FeedbackStore.verdictYes, for: day)
        check(store.count == 1, "点「准」后有 1 条")
        check(store.verdict(for: day.date) == FeedbackStore.verdictYes, "今日结论=准")
        let lines1 = ((try? String(contentsOf: url, encoding: .utf8))?
            .split(separator: "\n", omittingEmptySubsequences: true).count) ?? 0
        check(lines1 == 1, "JSONL 落盘 1 行（实际 \(lines1)）")

        // 2. 字段完整、取值正确
        let firstLine = (try? Data(contentsOf: url))?
            .split(separator: 0x0A).first.map { Data($0) }
        if let firstLine,
           let object = try? JSONSerialization.jsonObject(with: firstLine) as? [String: Any] {
            let expected: Set<String> = ["date", "ganzhi", "level", "score", "use_god_state", "verdict", "created_at"]
            check(Set(object.keys) == expected, "字段完整：\(expected.sorted().joined(separator: ","))")
            check(object["date"] as? String == day.date, "date=\(day.date)")
            check(object["ganzhi"] as? String == day.ganzhi, "ganzhi=\(day.ganzhi)")
            check(object["level"] as? String == day.level, "level=\(day.level)")
            check(object["verdict"] as? String == FeedbackStore.verdictYes, "verdict=准")
            check((object["score"] as? NSNumber)?.doubleValue == day.score, "score=\(day.score)")
            check(object["use_god_state"] as? String == "到位", "use_god_state=到位")
            let created = object["created_at"] as? String ?? ""
            check(!created.isEmpty, "created_at 非空")
        } else {
            check(false, "能解析 JSONL 首行")
        }

        // 3. 改选「不准」：同一天仍只有 1 行
        store.toggle(FeedbackStore.verdictNo, for: day)
        check(store.count == 1, "改选后仍 1 条")
        check(store.verdict(for: day.date) == FeedbackStore.verdictNo, "今日结论=不准")

        // 4. 再点一次「不准」= 取消
        store.toggle(FeedbackStore.verdictNo, for: day)
        check(store.count == 0, "再点一次取消，剩 0 条")
        let size = (try? Data(contentsOf: url))?.count ?? -1
        check(size == 0, "取消后文件为空（实际 \(size) 字节）")

        // 5. 两天各一条 + 导出
        store.toggle(FeedbackStore.verdictYes, for: day)
        store.toggle(FeedbackStore.verdictNo, for: other)
        check(store.count == 2, "两天各 1 条，共 2 条")
        check(store.recent(30).count == 2, "recent(30) 返回 2 条")

        let exportURL = dir.appendingPathComponent("export.jsonl")
        do {
            try store.export(to: exportURL)
            let exported = FeedbackStore.decodeJSONL((try? Data(contentsOf: exportURL)) ?? Data())
            check(exported.count == 2, "导出 2 条")
            check(exported.map(\.date) == [day.date, other.date].sorted(), "导出按日期升序")
        } catch {
            check(false, "导出失败：\(error)")
        }

        // 6. 重启后重新读取
        let reloaded = FeedbackStore(fileURL: url)
        check(reloaded.count == 2, "重新读取 2 条")

        print(ok ? "feedbackSelfTest=PASS" : "feedbackSelfTest=FAIL")
        return ok
    }

}
