import SwiftUI
import Combine

struct ContentView: View {
    let data: FortuneAppData
    var scrollable: Bool = true
    @ObservedObject var feedback: FeedbackStore = .shared
    @ObservedObject var notifications: NotificationScheduler = .shared

    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date()
    @State private var selectedDay: FortuneDay?
    @State private var showFeedbackSheet = false

    private var today: FortuneDay? { data.day(on: now) }
    private var tomorrow: FortuneDay? { data.previewDay(after: today) }
    private var week: [FortuneDay] { data.upcoming(after: today, count: 7) }
    private var month: FortuneMonth? { data.month(for: today) }
    private var year: FortuneYear? { data.year(on: now) }
    private var band: FortuneBand { FortuneBand.from(today?.score) }
    private var accent: Color { band.color }
    private var todayDimensions: FortuneDimensions? { data.dimensions(for: today) }

    private var heroAdvice: String {
        if let text = data.advice(for: today), !text.isEmpty {
            return text
        }
        return today.map { "\($0.tag)当值，\(band.hint)。" } ?? "暂无今日建议。"
    }

    var body: some View {
        ZStack {
            AppBackground(accent: accent)

            if scrollable {
                ScrollView {
                    content
                }
                .scrollIndicators(.hidden)
            } else {
                content
            }
        }
        .preferredColorScheme(.dark)
        // 首次启动请求通知权限，并预排未来 7 天；预览实例会自动跳过。
        .task {
            await notifications.start()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                now = Date()
                Task { await notifications.refresh() }
            }
        }
        // 按本机时间主动换日：每分钟对齐一次，跨过 00:00 自动切到新的一天。
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            let previousKey = FortuneDate.key(from: now)
            now = Date()
            // 换日时重排通知，保证「今日 / 明日预告」始终跟着本机日期走。
            if FortuneDate.key(from: now) != previousKey {
                Task { await notifications.refresh() }
            }
        }
        // 系统改时间 / 换时区时立即刷新。
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in
            now = Date()
            Task { await notifications.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            now = Date()
            Task { await notifications.refresh() }
        }
        .sheet(item: $selectedDay) { day in
            DayDetailSheet(day: day, data: data)
        }
        .sheet(isPresented: $showFeedbackSheet) {
            FeedbackSheet(store: feedback)
        }
        // 菜单「反馈记录…」通过通知打开 sheet，避免把 App 级状态传进 Window。
        .onReceive(NotificationCenter.default.publisher(for: .liuriShowFeedback)) { _ in
            showFeedbackSheet = true
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            hero
            tomorrowPreview
            todayDimensionsSection
            weekSection
            overviewRow
            Spacer(minLength: 8)
            footer
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    // MARK: - 今日 Hero

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.32),
                            Color(fortuneHex: 0x0E181F).opacity(0.96),
                            Color(fortuneHex: 0x080D12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [accent.opacity(0.36), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 96
                    )
                )
                .frame(width: 190, height: 190)
                .offset(x: 205, y: -22)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    Text("流日")
                        .font(.fortune(12.5, weight: .bold))
                        .tracking(3)
                        .foregroundStyle(FortuneTheme.gold)
                    Text("今日 · \(today?.weekdayLabel ?? "数据未覆盖")")
                        .font(.fortune(8.5, weight: .medium))
                        .tracking(1.1)
                        .foregroundStyle(FortuneTheme.teal.opacity(0.9))
                    Spacer(minLength: 4)
                    Text(today?.monthDayLabel ?? "—")
                        .font(.fortune(8.5))
                        .foregroundStyle(FortuneTheme.textSecondary)
                }

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(today?.ganzhi ?? "—")
                            .font(.ganzhi(38, weight: .semibold))
                            .foregroundStyle(FortuneTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        HStack(spacing: 5) {
                            if let tag = today?.tag {
                                Text(tag)
                                    .font(.fortune(8.5, weight: .semibold))
                                    .foregroundStyle(FortuneTheme.gold)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(FortuneTheme.gold.opacity(0.12))
                                    )
                                    .overlay(
                                        Capsule().strokeBorder(FortuneTheme.gold.opacity(0.35), lineWidth: 0.6)
                                    )
                            }
                            UseGodTag(state: today?.useGodState)
                            Text("流月 \(today?.monthGz ?? "—")")
                                .font(.fortune(8.5, weight: .medium))
                                .foregroundStyle(FortuneTheme.teal.opacity(0.95))
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(FortuneScale.scoreText(today?.score))
                                .font(.fortune(48, weight: .semibold))
                                .foregroundStyle(FortuneTheme.textPrimary)
                                .monospacedDigit()
                            Text("/5.0")
                                .font(.fortune(9, weight: .medium))
                                .foregroundStyle(FortuneTheme.textDim)
                        }
                        Text(today?.level ?? "—")
                            .font(.fortune(13, weight: .bold))
                            .foregroundStyle(accent)
                    }
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(accent)
                        .frame(width: 5, height: 5)
                    Text(heroAdvice)
                        .font(.fortune(9.5, weight: .medium))
                        .foregroundStyle(FortuneTheme.textSecondary)
                        .lineSpacing(2)
                        .lineLimit(6)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 2)
                    if !week.isEmpty {
                        Text(FortuneTrend.headline(week))
                            .font(.fortune(7.5, weight: .semibold))
                            .foregroundStyle(FortuneTheme.teal.opacity(0.9))
                    }
                }

                FeedbackButtons(day: today, store: feedback)
            }
            .padding(13)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [accent.opacity(0.5), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
        )
    }

    // MARK: - 明日预览

    private var tomorrowPreview: some View {
        TomorrowPreviewCard(tomorrow: tomorrow, data: data) { day in
            selectedDay = day
        }
    }

    // MARK: - 今日四维

    private var todayDimensionsSection: some View {
        FortunePanel("今日四维", subtitle: todayDimensions == nil ? nil : "行动参考") {
            if let dimensions = todayDimensions {
                VStack(alignment: .leading, spacing: 6) {
                    DimensionLine(label: "事业", text: dimensions.career, tint: FortuneTheme.gold, lineLimit: 3)
                    dimensionDivider
                    DimensionLine(label: "财运", text: dimensions.money, tint: FortuneTheme.teal, lineLimit: 3)
                    dimensionDivider
                    DimensionLine(label: "健康", text: dimensions.health, tint: FortuneTheme.goldSoft, lineLimit: 3)
                    dimensionDivider
                    DimensionLine(label: "感情", text: dimensions.love, tint: FortuneTheme.teal.opacity(0.78), lineLimit: 3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("暂无今日四维数据。")
                    .font(.fortune(10))
                    .foregroundStyle(FortuneTheme.textSecondary)
            }
        }
    }

    private var dimensionDivider: some View {
        Rectangle()
            .fill(FortuneTheme.line.opacity(0.55))
            .frame(height: 0.5)
            .padding(.leading, 35)
    }

    // MARK: - 未来 7 天走势

    private var weekSection: some View {
        FortunePanel(
            "未来 7 天走势",
            subtitle: week.isEmpty ? "评分 1–5" : "评分 1–5 · \(FortuneTrend.headline(week))"
        ) {
            if week.isEmpty {
                Text("暂无后续数据。")
                    .font(.fortune(10))
                    .foregroundStyle(FortuneTheme.textSecondary)
            } else {
                FortuneTrendChart(days: week, height: 100) { day in
                    selectedDay = day
                }
                VStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.element.id) { index, day in
                        Button {
                            selectedDay = day
                        } label: {
                            weekRow(day)
                        }
                        .buttonStyle(.plain)
                        .help("查看 \(day.monthDayLabel) 详情")
                        if index < week.count - 1 {
                            Rectangle()
                                .fill(FortuneTheme.line.opacity(0.6))
                                .frame(height: 0.5)
                                .padding(.leading, 2)
                        }
                    }
                }
            }
        }
    }

    private func weekRow(_ day: FortuneDay) -> some View {
        let dayBand = FortuneBand.from(day.score)

        return HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text(day.weekdayShort)
                    .font(.fortune(9.5, weight: .medium))
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text(day.shortDateLabel)
                    .font(.fortune(6.8))
                    .foregroundStyle(FortuneTheme.textDim)
            }
            .frame(width: 34, alignment: .leading)

            Text(day.ganzhi)
                .font(.ganzhi(11.5, weight: .medium))
                .foregroundStyle(FortuneTheme.textPrimary)
                .frame(width: 30, alignment: .leading)

            Text(day.tag)
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.textSecondary)
                .lineLimit(1)
                .frame(width: 30, alignment: .leading)

            Text(day.level)
                .font(.fortune(8, weight: .semibold))
                .foregroundStyle(dayBand.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 54, alignment: .leading)

            ScoreTrack(score: day.score, color: dayBand.color)
                .frame(height: 4)

            Text(FortuneScale.scoreText(day.score))
                .font(.fortune(10.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(FortuneTheme.textPrimary)
                .frame(width: 24, alignment: .trailing)

            Image(systemName: "chevron.right")
                .font(.system(size: 6.5, weight: .bold))
                .foregroundStyle(FortuneTheme.textFaint)
                .frame(width: 6)
        }
        .frame(height: 27)
        .contentShape(Rectangle())
    }

    // MARK: - 本月 / 本年

    private var overviewRow: some View {
        HStack(alignment: .top, spacing: 8) {
            monthCard
            yearCard
        }
    }

    private var monthCard: some View {
        OverviewCard(title: "本月概况", subtitle: month.map { "\($0.monthGz)月" }) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(month?.monthGz ?? "—")
                    .font(.ganzhi(19, weight: .semibold))
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text(month?.level ?? "—")
                    .font(.fortune(8, weight: .semibold))
                    .foregroundStyle(FortuneScale.color(month?.avgScore))
                Spacer(minLength: 2)
                Text(FortuneScale.scoreText(month?.avgScore))
                    .font(.fortune(17, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text("/5.0")
                    .font(.fortune(6.5))
                    .foregroundStyle(FortuneTheme.textDim)
            }

            Text(month.map { "\($0.start) – \($0.end) · \($0.days) 天" } ?? "—")
                .font(.fortune(6.8))
                .foregroundStyle(FortuneTheme.textDim)
                .lineLimit(1)
                .minimumScaleFactor(0.62)

            FortuneMiniBars(buckets: monthBuckets, height: 24)

            Text(digest(month?.summary, maxSentences: 5))
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.textSecondary)
                .lineSpacing(1.5)
                .lineLimit(10)
                .fixedSize(horizontal: false, vertical: true)

            if let month, !month.dimensions.isEmpty {
                compactDimensions(month.dimensions)
            }
        }
    }

    private var yearCard: some View {
        OverviewCard(title: "本年概况", subtitle: year?.yearGz) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(year?.yearGz ?? "—")
                    .font(.ganzhi(19, weight: .semibold))
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text(year?.level ?? "—")
                    .font(.fortune(8, weight: .semibold))
                    .foregroundStyle(FortuneScale.color(year?.avgScore))
                Spacer(minLength: 2)
                Text(FortuneScale.scoreText(year?.avgScore))
                    .font(.fortune(17, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text("/5.0")
                    .font(.fortune(6.5))
                    .foregroundStyle(FortuneTheme.textDim)
            }

            if let year {
                Text("发力 \(year.goodCount) 天 · 避坑 \(year.badCount) 天")
                    .font(.fortune(6.8))
                    .foregroundStyle(FortuneTheme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
            }

            FortuneMiniBars(buckets: yearBuckets, height: 24, showsLabels: true)

            Text(digest(year?.summary, maxSentences: 8))
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.textSecondary)
                .lineSpacing(1.5)
                .lineLimit(14)
                .fixedSize(horizontal: false, vertical: true)

            if let year, !year.dimensions.isEmpty {
                compactDimensions(year.dimensions)
            }
        }
    }

    /// 月 / 年卡里的紧凑四维：标签 + 两行内文字，接在摘要下面。
    private func compactDimensions(_ dimensions: FortuneDimensions) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Rectangle()
                .fill(FortuneTheme.line.opacity(0.55))
                .frame(height: 0.5)
                .padding(.vertical, 1)
            DimensionLine(label: "事业", text: dimensions.career, tint: FortuneTheme.gold, lineLimit: 2, compact: true)
            DimensionLine(label: "财运", text: dimensions.money, tint: FortuneTheme.teal, lineLimit: 2, compact: true)
            DimensionLine(label: "健康", text: dimensions.health, tint: FortuneTheme.goldSoft, lineLimit: 2, compact: true)
            DimensionLine(label: "感情", text: dimensions.love, tint: FortuneTheme.teal.opacity(0.78), lineLimit: 2, compact: true)
        }
        .padding(.top, 2)
    }

    /// 概况卡只放最必要的一两句，避免长段落在小卡里被省略号截断。
    private func digest(_ text: String?, maxSentences: Int) -> String {
        guard let text, !text.isEmpty else { return "暂无摘要。" }
        var result = ""
        var count = 0
        for character in text {
            result.append(character)
            if character == "。" {
                count += 1
                if count >= maxSentences { break }
            }
        }
        return result
    }

    private var monthDays: [FortuneDay] {
        guard let month else { return [] }
        return data.days.filter { $0.date >= month.start && $0.date <= month.end }
    }

    /// 本月按 7 天切段，段均分即柱高。
    private var monthBuckets: [FortuneBucket] {
        let days = monthDays
        guard !days.isEmpty else { return [] }

        var buckets: [FortuneBucket] = []
        var start = 0
        while start < days.count {
            let end = min(start + 7, days.count)
            let slice = Array(days[start..<end])
            let average = slice.reduce(0) { $0 + $1.score } / Double(slice.count)
            let label = slice.first.map { "\($0.dayNumber)" } ?? ""
            buckets.append(FortuneBucket(id: "m\(start)", label: label, score: average))
            start = end
        }
        return buckets
    }

    /// 本年按月均分；只画有数据的月份，避免整条走势条大半为空。
    private var yearBuckets: [FortuneBucket] {
        guard let year else { return [] }
        let days = data.days.filter { $0.date >= year.start && $0.date <= year.end }
        guard !days.isEmpty else { return [] }

        var grouped: [Int: [Double]] = [:]
        for day in days {
            grouped[day.monthNumber, default: []].append(day.score)
        }

        return grouped.keys.sorted().map { monthNumber in
            let scores = grouped[monthNumber] ?? []
            let average = scores.reduce(0, +) / Double(max(scores.count, 1))
            return FortuneBucket(id: "y\(monthNumber)", label: "\(monthNumber)", score: average)
        }
    }

    // MARK: - 底部

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            notificationRow
            HStack(spacing: 5) {
                Circle()
                    .fill(accent)
                    .frame(width: 4, height: 4)
                Text("添加桌面小组件：右键桌面 → 编辑小组件 → 搜索「流日」")
                    .font(.fortune(8))
                    .foregroundStyle(FortuneTheme.textDim)
                Spacer(minLength: 4)
                Button {
                    showFeedbackSheet = true
                } label: {
                    Text("反馈记录")
                        .font(.fortune(8, weight: .semibold))
                        .foregroundStyle(FortuneTheme.teal.opacity(0.9))
                }
                .buttonStyle(.plain)
                .help("查看本机反馈记录")
            }
            Text("数据截至 2031-12-31 · 本机只读 · 无网络请求 · 仅供参考，不替代现实决策")
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.textFaint)
        }
        .padding(.horizontal, 2)
    }

    /// 页脚通知开关 + 下一次提醒时间；被系统拒绝时给一个跳转入口。
    private var notificationRow: some View {
        HStack(spacing: 5) {
            Image(systemName: "bell.badge")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(FortuneTheme.teal.opacity(0.9))

            Text("通知")
                .font(.fortune(8, weight: .semibold))
                .foregroundStyle(FortuneTheme.textSecondary)

            Toggle("", isOn: notificationBinding)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(FortuneTheme.teal)
                .help("每天 09:00 推送今日与明日运势（本机生成）")

            Text(notifications.statusText)
                .font(.fortune(7.5))
                .foregroundStyle(notifications.needsSystemSettings ? FortuneTheme.goldSoft : FortuneTheme.textDim)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .help("未来 7 天已预排 \(notifications.plannedCount) 条")

            Spacer(minLength: 2)

            if notifications.needsSystemSettings {
                Button("去系统设置开启") {
                    notifications.openSystemNotificationSettings()
                }
                .font(.fortune(7.5, weight: .semibold))
                .foregroundStyle(FortuneTheme.teal)
                .buttonStyle(.plain)
                .help("打开系统设置 → 通知 → 流日")
            }
        }
        .padding(.horizontal, 2)
    }

    private var notificationBinding: Binding<Bool> {
        Binding(
            get: { notifications.isEnabled },
            set: { enabled in
                Task { await notifications.setEnabled(enabled) }
            }
        )
    }
}

// MARK: - 面板

struct FortunePanel<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content

    init(_ title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.fortune(9.5, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(FortuneTheme.gold)
                Spacer(minLength: 4)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.fortune(8, weight: .medium))
                        .tracking(0.6)
                        .foregroundStyle(FortuneTheme.textDim)
                }
            }
            content
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FortuneTheme.panel.opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(FortuneTheme.panelStroke, lineWidth: 0.6)
                )
        )
    }
}

struct OverviewCard<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content

    init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.fortune(8.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(FortuneTheme.gold)
                Spacer(minLength: 2)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.fortune(7.5, weight: .medium))
                        .foregroundStyle(FortuneTheme.textDim)
                }
            }
            content
        }
        .padding(9)
        .frame(maxWidth: .infinity, minHeight: 146, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FortuneTheme.panel.opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(FortuneTheme.panelStroke, lineWidth: 0.6)
                )
        )
    }
}

/// 四维单行：等宽标签 + 正文。今日卡用常规字号，月 / 年卡用 compact 字号。
struct DimensionLine: View {
    let label: String
    let text: String
    let tint: Color
    var lineLimit: Int = 3
    var compact: Bool = false
    /// 详情页展示完整四维，不截断。
    var fullText: Bool = false

    private var effectiveLineLimit: Int? { fullText ? nil : lineLimit }

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 4 : 7) {
            Text(label)
                .font(.ganzhi(compact ? 7 : 8.5, weight: .bold))
                .tracking(compact ? 0.4 : 1.5)
                .foregroundStyle(tint)
                .frame(width: compact ? 22 : 28, alignment: .leading)
            Text(text)
                .font(.fortune(compact ? 7 : 8.6))
                .foregroundStyle(FortuneTheme.textSecondary)
                .lineSpacing(compact ? 1 : 2)
                .lineLimit(effectiveLineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 评分条：以 1.0–5.0 为刻度，填充到当日分数。
struct ScoreTrack: View {
    let score: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.10))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.45), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, geo.size.width * max(0.04, FortuneScale.fraction(score))))
            }
        }
        .frame(height: 4)
    }
}
