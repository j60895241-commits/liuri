import Foundation
import Combine
import UserNotifications
import AppKit

// MARK: - 预排计划

/// 一条待排期的每日通知。标题与正文全部由本机流日数据生成，不联网。
struct LiuriNotification: Identifiable, Equatable {
    /// 通知对应的流日，`YYYY-MM-DD`。
    let date: String
    let fireDate: Date
    let title: String
    let body: String
    /// 明日若是避坑日 / 库动日 / 发力日时的特别提示。
    let specialLine: String?

    var id: String { date }
}

/// 纯计算的通知计划器：不碰 `UNUserNotificationCenter`，
/// 因此 `--notify-selftest` 与预览渲染都能安全调用。
enum LiuriNotificationPlanner {
    static let hour = 9
    static let minute = 0
    static let defaultDays = 7
    static let identifierPrefix = "liuri.daily."

    // MARK: 内容

    /// 明日重要日提示；优先级：避坑 > 库动 > 发力。
    static func importantLine(for tomorrow: FortuneDay?) -> String? {
        guard let tomorrow else { return nil }

        if tomorrow.score <= 2.0 {
            return "明天是避坑日（评分 \(FortuneScale.scoreText(tomorrow.score))），重要签约/大额支出建议避开"
        }
        if isStorageMoving(tomorrow) {
            return "明天财库被冲开，旧账/退款/尾款可能有回音"
        }
        if tomorrow.score >= 4.5 {
            return "明天是发力日（\(FortuneScale.scoreText(tomorrow.score)) 分），适合推进关键事"
        }
        return nil
    }

    /// 「库动日」：辰日与原局 / 流月 / 流年形成辰戌冲、辰辰自刑或辰酉合。
    /// 关系标签由引擎生成本机数据，App 只读，不暴露四柱本身。
    static func isStorageMoving(_ day: FortuneDay) -> Bool {
        guard let relations = day.relations, !relations.isEmpty else { return false }
        return relations.contains { relation in
            relation.hasPrefix("辰戌冲")
                || relation.hasPrefix("辰辰自刑")
                || relation.hasPrefix("辰酉合")
        }
    }

    /// 通知标题：「流日 · 12月9日 丙午」。
    static func title(for day: FortuneDay) -> String {
        "流日 · \(day.monthDayLabel) \(day.ganzhi)"
    }

    /// 通知正文：今日干支 / 评级 / 分数 / 用神状态 + 明日预告 + 重要日提示。
    static func body(for day: FortuneDay, tomorrow: FortuneDay?) -> String {
        var lines = [
            "今日 \(day.ganzhi) · \(day.level) \(FortuneScale.scoreText(day.score))/5.0 · \(day.useGodLabel ?? "用神未标注")"
        ]

        if let tomorrow {
            lines.append(
                "明日预告：\(tomorrow.monthDayLabel) \(tomorrow.ganzhi) · \(tomorrow.level) \(FortuneScale.scoreText(tomorrow.score)) · \(tomorrow.useGodLabel ?? "用神未标注")"
            )
        } else {
            lines.append("明日预告：暂无数据")
        }

        if let special = importantLine(for: tomorrow) {
            lines.append(special)
        }
        return lines.joined(separator: "\n")
    }

    // MARK: 排期

    /// 下一次 09:00（本地时区）。已过当天 09:00 就排到明天。
    static func nextFireDate(after now: Date, calendar: Calendar = FortuneDate.calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = hour
        components.minute = minute
        components.second = 0
        components.nanosecond = 0
        guard var candidate = calendar.date(from: components) else { return nil }
        if candidate <= now {
            guard let next = calendar.date(byAdding: .day, value: 1, to: candidate) else { return nil }
            candidate = next
        }
        return candidate
    }

    /// 一次性预排未来 `count` 天（默认 7 天）的 09:00 通知。
    /// 没有对应流日数据的日子直接跳过，避免发出空白通知。
    static func plan(
        days: [FortuneDay],
        now: Date = Date(),
        calendar: Calendar = FortuneDate.calendar,
        count: Int = defaultDays
    ) -> [LiuriNotification] {
        guard count > 0, !days.isEmpty,
              let first = nextFireDate(after: now, calendar: calendar) else { return [] }

        var indexByDate: [String: Int] = [:]
        for (index, day) in days.enumerated() {
            indexByDate[day.date] = index
        }

        var result: [LiuriNotification] = []
        for offset in 0..<count {
            guard let fire = calendar.date(byAdding: .day, value: offset, to: first) else { continue }
            let key = FortuneDate.key(from: fire, calendar: calendar)
            guard let index = indexByDate[key] else { continue }

            let day = days[index]
            let tomorrow = index + 1 < days.count ? days[index + 1] : nil
            result.append(
                LiuriNotification(
                    date: key,
                    fireDate: fire,
                    title: title(for: day),
                    body: body(for: day, tomorrow: tomorrow),
                    specialLine: importantLine(for: tomorrow)
                )
            )
        }
        return result
    }

    /// 「12月10日 09:00」。
    static func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .current
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - 系统通知调度

/// 本机通知开关 + 权限状态 + 未来 7 天预排。
///
/// - 权限：首次启动时请求一次；用户拒绝后不重复弹窗，界面提示去系统设置。
/// - 排期：`UNCalendarNotificationTrigger` 一次性预排 7 天，每天本地 09:00；
///   App 启动 / 切前台 / 换日时重新排，内容始终取本机数据。
/// - 预览与自检使用 `preview` 实例，不触碰通知中心。
final class NotificationScheduler: ObservableObject {
    static let shared = NotificationScheduler()

    static let enabledDefaultsKey = "liuri.notifications.enabled"

    @Published private(set) var isEnabled: Bool
    @Published private(set) var authorization: UNAuthorizationStatus
    @Published private(set) var nextFireDate: Date?
    @Published private(set) var plannedCount: Int = 0
    @Published private(set) var lastError: String?
    @Published private(set) var lastPlan: [LiuriNotification] = []

    private let data: FortuneAppData
    private let defaults: UserDefaults?
    private let isPreview: Bool
    private let now: () -> Date
    private var didStart = false
    private var center: UNUserNotificationCenter? {
        isPreview ? nil : UNUserNotificationCenter.current()
    }

    init(
        data: FortuneAppData = .shared,
        defaults: UserDefaults? = .standard,
        preview: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        self.data = data
        self.defaults = preview ? nil : defaults
        self.isPreview = preview
        self.now = now

        if preview {
            self.isEnabled = true
            self.authorization = .authorized
        } else {
            if let defaults, defaults.object(forKey: Self.enabledDefaultsKey) != nil {
                self.isEnabled = defaults.bool(forKey: Self.enabledDefaultsKey)
            } else {
                self.isEnabled = true
            }
            self.authorization = .notDetermined
        }
        refreshPurePlan()
    }

    // MARK: 对外状态

    var statusText: String {
        if !isEnabled { return "已关闭" }
        switch authorization {
        case .authorized, .provisional, .ephemeral:
            guard let nextFireDate else { return "每天 09:00 · 暂无预排" }
            return "每天 09:00 · 下一次 \(LiuriNotificationPlanner.timeText(nextFireDate))"
        case .denied:
            return "系统通知未开启"
        case .notDetermined:
            return "每天 09:00 · 等待系统授权"
        @unknown default:
            return "每天 09:00"
        }
    }

    var needsSystemSettings: Bool {
        isEnabled && authorization == .denied
    }

    var isAuthorized: Bool {
        switch authorization {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    // MARK: 生命周期

    /// 启动时调用：首次请求权限，然后预排 7 天。重复调用等同于刷新。
    func start() async {
        guard !isPreview else { return }
        guard !didStart else {
            await refresh()
            return
        }
        didStart = true

        await refreshAuthorization()
        guard isEnabled else {
            await removeScheduled()
            return
        }

        if authorization == .notDetermined {
            _ = await requestAuthorization()
        }

        if isAuthorized {
            await reschedule()
        } else {
            clearLocalPlan()
        }
    }

    /// 切前台 / 换日 / 从系统设置返回时调用：重新读权限并重排。
    func refresh() async {
        guard !isPreview else {
            refreshPurePlan()
            return
        }
        await refreshAuthorization()

        guard isEnabled else {
            await removeScheduled()
            return
        }

        if isAuthorized {
            await reschedule()
        } else {
            clearLocalPlan()
        }
    }

    /// 设置里的开关；默认开，选择写入本机 UserDefaults。
    func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        defaults?.set(enabled, forKey: Self.enabledDefaultsKey)

        guard enabled else {
            clearLocalPlan()
            await removeScheduled()
            return
        }

        refreshPurePlan()
        await refreshAuthorization()
        if authorization == .notDetermined {
            _ = await requestAuthorization()
        }
        if isAuthorized {
            await reschedule()
        }
    }

    /// 被系统拒绝后跳转到「系统设置 → 通知」。
    func openSystemNotificationSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension",
            "x-apple.systempreferences:com.apple.preference.notifications"
        ]
        for value in candidates {
            if let url = URL(string: value), NSWorkspace.shared.open(url) { return }
        }
    }

    // MARK: 权限

    private func refreshAuthorization() async {
        guard let center else { return }
        let settings = await center.notificationSettings()
        authorization = settings.authorizationStatus
    }

    @discardableResult
    private func requestAuthorization() async -> Bool {
        guard let center else { return false }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
            await refreshAuthorization()
            return isAuthorized
        } catch {
            lastError = "请求通知权限失败：\(error.localizedDescription)"
            await refreshAuthorization()
            return false
        }
    }

    // MARK: 排期

    private func reschedule() async {
        guard let center else { return }
        await refreshAuthorization()
        guard isEnabled, isAuthorized else {
            clearLocalPlan()
            return
        }

        let plan = LiuriNotificationPlanner.plan(days: data.days, now: now())
        lastPlan = plan
        plannedCount = plan.count
        nextFireDate = plan.first?.fireDate

        // 只清理本 App 的每日通知，重复 identifier 的 add 本身会覆盖。
        let pending = await center.pendingNotificationRequests()
        let oldIdentifiers = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(LiuriNotificationPlanner.identifierPrefix) }
        if !oldIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: oldIdentifiers)
        }

        var failure: String?
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            content.threadIdentifier = "liuri.daily"
            content.userInfo = ["date": item.date]

            var components = FortuneDate.calendar.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: item.fireDate
            )
            components.second = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: LiuriNotificationPlanner.identifierPrefix + item.date,
                content: content,
                trigger: trigger
            )

            do {
                try await center.add(request)
            } catch {
                failure = "预排通知失败：\(error.localizedDescription)"
            }
        }
        lastError = failure
    }

    private func removeScheduled() async {
        guard let center else {
            clearLocalPlan()
            return
        }
        let pending = await center.pendingNotificationRequests()
        let identifiers = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(LiuriNotificationPlanner.identifierPrefix) }
        if !identifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
        clearLocalPlan()
    }

    private func refreshPurePlan() {
        guard isEnabled else {
            clearLocalPlan()
            return
        }
        let plan = LiuriNotificationPlanner.plan(days: data.days, now: now())
        lastPlan = plan
        plannedCount = plan.count
        nextFireDate = plan.first?.fireDate
    }

    private func clearLocalPlan() {
        lastPlan = []
        plannedCount = 0
        nextFireDate = nil
    }
}

// MARK: - 自检

/// `--notify-selftest`：只跑纯计算，不申请权限、不发送通知。
enum NotificationSelfTest {
    static func run(data: FortuneAppData) -> Bool {
        var ok = true
        func check(_ condition: Bool, _ message: String) {
            if condition {
                print("  ok   \(message)")
            } else {
                print("  FAIL \(message)")
                ok = false
            }
        }

        // 1. 真实数据：预排条数、下一条时间、内容摘要。
        let plan = LiuriNotificationPlanner.plan(days: data.days, now: Date())
        print("notifyPlan count=\(plan.count) next=\(plan.first.map { iso($0.fireDate) } ?? "-")")
        check(!plan.isEmpty, "真实数据能排出通知")
        check(plan.count <= LiuriNotificationPlanner.defaultDays, "预排不超过 7 条")
        if let first = plan.first {
            let compact = first.body.replacingOccurrences(of: "\n", with: " | ")
            print("notifySummary title=\(first.title)")
            print("notifySummary body=\(compact)")
            check(first.body.contains("今日"), "正文含今日干支 / 评级")
            check(first.body.contains("明日预告"), "正文含明日预告")
            check(plan.allSatisfy { $0.fireDate > Date() }, "所有预排时间都在未来")
        }

        // 2. 固定时区夹具：验证三类重要日、优先级与 09:00 边界。
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600) ?? .current

        func day(
            _ date: String,
            _ ganzhi: String,
            score: Double,
            level: String = "平稳",
            useGod: String? = "平",
            relations: [String]? = nil
        ) -> FortuneDay {
            FortuneDay(
                date: date,
                ganzhi: ganzhi,
                score: score,
                level: level,
                tag: "正官",
                monthGz: "庚子",
                useGodState: useGod,
                hidden: nil,
                relations: relations
            )
        }

        let fixture = [
            day("2026-12-09", "丁巳", score: 3.6, useGod: "到位"),
            day("2026-12-10", "戊午", score: 1.8, level: "起伏大", useGod: "受制"),
            day("2026-12-11", "己未", score: 3.0, relations: ["辰戌冲"]),
            day("2026-12-12", "庚申", score: 3.1, relations: ["辰辰自刑"]),
            day("2026-12-13", "辛酉", score: 3.2, relations: ["辰酉合·月令"]),
            day("2026-12-14", "壬戌", score: 4.7, level: "大顺", useGod: "到位"),
            day("2026-12-15", "癸亥", score: 3.2)
        ]

        let avoid = LiuriNotificationPlanner.importantLine(for: fixture[1])
        check(avoid?.contains("避坑日") == true, "避坑日提示：\(avoid ?? "<nil>")")
        let storageClash = LiuriNotificationPlanner.importantLine(for: fixture[2])
        check(storageClash?.contains("财库被冲开") == true, "库动日·辰戌冲：\(storageClash ?? "<nil>")")
        let storageSelf = LiuriNotificationPlanner.importantLine(for: fixture[3])
        check(storageSelf?.contains("财库被冲开") == true, "库动日·辰辰自刑：\(storageSelf ?? "<nil>")")
        let storageCombine = LiuriNotificationPlanner.importantLine(for: fixture[4])
        check(storageCombine?.contains("财库被冲开") == true, "库动日·辰酉合：\(storageCombine ?? "<nil>")")
        let power = LiuriNotificationPlanner.importantLine(for: fixture[5])
        check(power?.contains("发力日") == true, "发力日提示：\(power ?? "<nil>")")
        check(LiuriNotificationPlanner.importantLine(for: fixture[6]) == nil, "普通日没有特别提示")

        let content = LiuriNotificationPlanner.body(for: fixture[0], tomorrow: fixture[1])
        check(content.contains("丁巳"), "正文含今日干支")
        check(content.contains("3.6") && content.contains("平稳"), "正文含今日评级与分数")
        check(content.contains("用神到位"), "正文含用神状态")
        check(content.contains("12月10日 戊午"), "正文含明日预告")
        check(content.contains("避坑日"), "正文含重要日提示")

        let atMorning = date(2026, 12, 9, 8, 59, calendar: calendar)
        let atNoon = date(2026, 12, 9, 12, 0, calendar: calendar)
        let afterNine = date(2026, 12, 9, 9, 1, calendar: calendar)
        let morningFire = LiuriNotificationPlanner.nextFireDate(after: atMorning, calendar: calendar)
        let noonFire = LiuriNotificationPlanner.nextFireDate(after: atNoon, calendar: calendar)
        let afterFire = LiuriNotificationPlanner.nextFireDate(after: afterNine, calendar: calendar)
        check(morningFire.map { calendar.component(.hour, from: $0) } == 9, "08:59 后下一条是 09:00")
        check(calendar.component(.day, from: noonFire ?? atNoon) == 10, "中午过后下一条排到明天")
        check(calendar.component(.day, from: afterFire ?? afterNine) == 10, "09:01 后下一条排到明天")

        let fixturePlan = LiuriNotificationPlanner.plan(
            days: fixture,
            now: atNoon,
            calendar: calendar,
            count: 7
        )
        check(fixturePlan.count == 6, "夹具排期 6 条（12/10–12/15）")
        check(fixturePlan.first?.title.contains("戊午") == true, "首条通知对应 12月10日")
        check(fixturePlan.first?.specialLine?.contains("财库被冲开") == true, "首条通知带库动提醒")

        print(ok ? "notifySelfTest=PASS" : "notifySelfTest=FAIL")
        return ok
    }

    private static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int,
        _ minute: Int,
        calendar: Calendar
    ) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? Date()
    }

    private static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
