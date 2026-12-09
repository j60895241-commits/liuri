import SwiftUI

// MARK: - 明日四维亮点

/// 从四维里挑出「最值得注意」的一条。
/// 先看提醒 / 风险类词，再看信息量；同分时按财运、健康、事业、感情排序，
/// 保证每天都有稳定、可解释的一句，而不是随机取。
enum FortuneDimensionSpotlight {
    struct Highlight {
        let label: String
        let text: String
        let tint: Color
    }

    private static let cautionWords = [
        "忌", "避免", "不宜", "谨慎", "小心", "留意", "注意", "防", "少", "别",
        "破耗", "风险", "压力", "消耗", "熬夜", "受制", "偏慢", "放缓", "收敛",
        "守", "缓", "疲", "燥", "冲", "刑", "克"
    ]

    static func pick(from dimensions: FortuneDimensions?) -> Highlight? {
        guard let dimensions else { return nil }

        let candidates: [(label: String, text: String, tint: Color)] = [
            ("财运", dimensions.money, FortuneTheme.teal),
            ("健康", dimensions.health, FortuneTheme.goldSoft),
            ("事业", dimensions.career, FortuneTheme.gold),
            ("感情", dimensions.love, FortuneTheme.teal.opacity(0.78))
        ]

        var best: (hits: Int, length: Int, order: Int, highlight: Highlight)?

        for (order, candidate) in candidates.enumerated() {
            let text = candidate.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            let hits = cautionWords.reduce(0) { $0 + occurrences(of: $1, in: text) }
            let highlight = Highlight(
                label: candidate.label,
                text: firstSentence(text),
                tint: candidate.tint
            )

            guard let current = best else {
                best = (hits, text.count, order, highlight)
                continue
            }

            if hits > current.hits
                || (hits == current.hits && text.count > current.length)
                || (hits == current.hits && text.count == current.length && order < current.order) {
                best = (hits, text.count, order, highlight)
            }
        }

        return best?.highlight
    }

    private static func occurrences(of needle: String, in text: String) -> Int {
        guard !needle.isEmpty else { return 0 }
        return text.components(separatedBy: needle).count - 1
    }

    /// 卡片只放一句，避免把整段四维塞进小卡。
    private static func firstSentence(_ text: String) -> String {
        if let dot = text.firstIndex(of: "。") {
            let sentence = String(text[..<dot]).trimmingCharacters(in: .whitespaces)
            if !sentence.isEmpty { return sentence }
        }
        return text
    }
}

// MARK: - 明日预览卡

/// Hero 下方的明日预览：日期、干支、评级、分数，外加四维里最值得注意的一句。
/// 明天没有数据时（例如今天是数据最后一天）显示「暂无」并禁用点击。
struct TomorrowPreviewCard: View {
    let tomorrow: FortuneDay?
    let data: FortuneAppData
    let onOpen: (FortuneDay) -> Void

    private var band: FortuneBand { FortuneBand.from(tomorrow?.score) }
    private var accent: Color { band.color }
    private var spotlight: FortuneDimensionSpotlight.Highlight? {
        FortuneDimensionSpotlight.pick(from: data.dimensions(for: tomorrow))
    }

    var body: some View {
        Button {
            if let tomorrow { onOpen(tomorrow) }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text("明日预览")
                        .font(.fortune(9, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(FortuneTheme.gold)

                    Spacer(minLength: 4)

                    if let tomorrow {
                        Text("\(tomorrow.monthDayLabel) · \(tomorrow.weekdayShort)")
                            .font(.fortune(8.5, weight: .medium))
                            .foregroundStyle(FortuneTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(FortuneTheme.textDim)
                    } else {
                        Text("暂无")
                            .font(.fortune(8.5, weight: .medium))
                            .foregroundStyle(FortuneTheme.textDim)
                    }
                }

                if let tomorrow {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tomorrow.ganzhi)
                            .font(.ganzhi(19, weight: .semibold))
                            .foregroundStyle(FortuneTheme.textPrimary)
                            .lineLimit(1)

                        Text(tomorrow.level)
                            .font(.fortune(9.5, weight: .bold))
                            .foregroundStyle(accent)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Text(FortuneScale.scoreText(tomorrow.score))
                            .font(.fortune(20, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(FortuneTheme.textPrimary)

                        Text("/5.0")
                            .font(.fortune(7))
                            .foregroundStyle(FortuneTheme.textDim)
                    }

                    if let spotlight {
                        HStack(alignment: .top, spacing: 5) {
                            Text(spotlight.label)
                                .font(.fortune(7.5, weight: .bold))
                                .foregroundStyle(spotlight.tint)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(spotlight.tint.opacity(0.12)))

                            Text(spotlight.text)
                                .font(.fortune(8))
                                .foregroundStyle(FortuneTheme.textSecondary)
                                .lineSpacing(1.5)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)

                            Spacer(minLength: 0)
                        }
                    } else {
                        Text("明日暂无四维数据。")
                            .font(.fortune(8))
                            .foregroundStyle(FortuneTheme.textDim)
                    }
                } else {
                    Text("明天没有可预览的数据。")
                        .font(.fortune(9))
                        .foregroundStyle(FortuneTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 2)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(FortuneTheme.panelRaised.opacity(0.85))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                accent.opacity(tomorrow == nil ? 0.12 : 0.35),
                                lineWidth: 0.7
                            )
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(tomorrow == nil)
        .help(tomorrow == nil ? "暂无明日数据" : "查看明日详情")
    }
}

// MARK: - 单日详情

/// 单日详情 sheet：点明日预览卡、未来 7 天的任意一行、或趋势图上的点打开。
struct DayDetailSheet: View {
    let day: FortuneDay
    let data: FortuneAppData
    /// 预览出图时关掉滚动，让整页内容一次性排版出来。
    var scrollable: Bool = true

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            DayDetailView(day: day, data: data, scrollable: scrollable)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(FortuneTheme.textSecondary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(FortuneTheme.panelRaised))
                    .overlay(Circle().strokeBorder(FortuneTheme.panelStroke, lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .help("关闭")
            .padding(10)
        }
        .frame(width: 400, height: 620)
        .preferredColorScheme(.dark)
    }
}

struct DayDetailView: View {
    let day: FortuneDay
    let data: FortuneAppData
    var scrollable: Bool = true

    private var band: FortuneBand { FortuneBand.from(day.score) }
    private var accent: Color { band.color }
    private var advice: String? { data.advice(for: day) }
    private var dimensions: FortuneDimensions? { data.dimensions(for: day) }
    private var month: FortuneMonth? { data.month(for: day) }
    private var year: FortuneYear? {
        guard let date = FortuneDate.date(from: day.date) else { return nil }
        return data.year(on: date)
    }

    /// 只在今天 / 明天这类就近日期上打小标，其余不打扰。
    private var relativeLabel: String? {
        let now = Date()
        if day.date == FortuneDate.key(from: now) { return "今天" }
        guard let today = data.day(on: now),
              let tomorrow = data.upcoming(after: today, count: 1).first else { return nil }
        return day.date == tomorrow.date ? "明天" : nil
    }

    var body: some View {
        ZStack {
            AppBackground(accent: accent)

            if scrollable {
                ScrollView {
                    content
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                        .padding(.bottom, 14)
                }
                .scrollIndicators(.hidden)
            } else {
                content
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 14)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 9) {
            header
            adviceSection
            dimensionsSection
            flowSection
            footer
        }
    }

    // MARK: 顶部

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("流日详情")
                    .font(.fortune(9.5, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(FortuneTheme.gold)

                if let relativeLabel {
                    Text(relativeLabel)
                        .font(.fortune(7.5, weight: .semibold))
                        .foregroundStyle(FortuneTheme.teal)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(FortuneTheme.teal.opacity(0.12)))
                }

                Spacer(minLength: 4)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(day.monthNumber)月\(day.dayNumber)日")
                    .font(.fortune(21, weight: .bold))
                    .foregroundStyle(FortuneTheme.textPrimary)

                Text(day.weekdayLabel)
                    .font(.fortune(10, weight: .medium))
                    .foregroundStyle(FortuneTheme.textSecondary)

                Spacer(minLength: 2)
            }

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(day.ganzhi)
                        .font(.ganzhi(30, weight: .semibold))
                        .foregroundStyle(FortuneTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    HStack(spacing: 5) {
                        if !day.tag.isEmpty {
                            Text("十神 · \(day.tag)")
                                .font(.fortune(8, weight: .semibold))
                                .foregroundStyle(FortuneTheme.gold)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(FortuneTheme.gold.opacity(0.12)))
                                .overlay(
                                    Capsule().strokeBorder(FortuneTheme.gold.opacity(0.32), lineWidth: 0.6)
                                )
                        }

                        UseGodTag(state: day.useGodState, compact: true)

                        Text(day.level)
                            .font(.fortune(8.5, weight: .semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(accent.opacity(0.12)))
                    }

                    if !day.hiddenLabel.isEmpty {
                        Text("藏干：\(day.hiddenLabel)")
                            .font(.fortune(8.5, weight: .medium))
                            .foregroundStyle(FortuneTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(FortuneScale.scoreText(day.score))
                            .font(.fortune(36, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(FortuneTheme.textPrimary)
                        Text("/5.0")
                            .font(.fortune(8, weight: .medium))
                            .foregroundStyle(FortuneTheme.textDim)
                    }

                    Text("评级 · \(day.level)")
                        .font(.fortune(8, weight: .semibold))
                        .foregroundStyle(accent)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.26),
                            Color(fortuneHex: 0x0E181F).opacity(0.96),
                            Color(fortuneHex: 0x080D12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(accent.opacity(0.35), lineWidth: 0.8)
                )
        )
    }

    // MARK: 建议

    private var adviceSection: some View {
        FortunePanel("当日建议", subtitle: "气场与行动") {
            Text(advice ?? "暂无当日建议。")
                .font(.fortune(9.5))
                .foregroundStyle(FortuneTheme.textSecondary)
                .lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: 四维

    private var dimensionsSection: some View {
        FortunePanel("四维", subtitle: dimensions == nil ? nil : "完整文字") {
            if let dimensions {
                VStack(alignment: .leading, spacing: 7) {
                    DimensionLine(label: "事业", text: dimensions.career, tint: FortuneTheme.gold, fullText: true)
                    detailDivider
                    DimensionLine(label: "财运", text: dimensions.money, tint: FortuneTheme.teal, fullText: true)
                    detailDivider
                    DimensionLine(label: "健康", text: dimensions.health, tint: FortuneTheme.goldSoft, fullText: true)
                    detailDivider
                    DimensionLine(label: "感情", text: dimensions.love, tint: FortuneTheme.teal.opacity(0.78), fullText: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("暂无该日四维数据。")
                    .font(.fortune(9.5))
                    .foregroundStyle(FortuneTheme.textSecondary)
            }
        }
    }

    private var detailDivider: some View {
        Rectangle()
            .fill(FortuneTheme.line.opacity(0.55))
            .frame(height: 0.5)
            .padding(.leading, 35)
    }

    // MARK: 流月 / 流年

    private var flowSection: some View {
        FortunePanel("流月 · 流年", subtitle: "所属周期") {
            VStack(alignment: .leading, spacing: 6) {
                flowRow(
                    title: "流月",
                    gz: month?.monthGz,
                    level: month?.level,
                    average: month?.avgScore,
                    range: month.map { "\($0.start) – \($0.end) · \($0.days) 天" },
                    tint: FortuneTheme.teal
                )
                detailDivider
                flowRow(
                    title: "流年",
                    gz: year?.yearGz,
                    level: year?.level,
                    average: year?.avgScore,
                    range: year.map { "\($0.start) – \($0.end)" },
                    tint: FortuneTheme.gold
                )
            }
        }
    }

    private func flowRow(
        title: String,
        gz: String?,
        level: String?,
        average: Double?,
        range: String?,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(title)
                    .font(.fortune(7.5, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 26, alignment: .leading)

                Text(gz ?? "—")
                    .font(.ganzhi(14, weight: .semibold))
                    .foregroundStyle(FortuneTheme.textPrimary)

                Text(level ?? "—")
                    .font(.fortune(8, weight: .semibold))
                    .foregroundStyle(FortuneScale.color(average))

                Spacer(minLength: 2)

                Text(FortuneScale.scoreText(average))
                    .font(.fortune(13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FortuneTheme.textPrimary)

                Text("/5.0")
                    .font(.fortune(6.5))
                    .foregroundStyle(FortuneTheme.textDim)
            }

            Text(range ?? "—")
                .font(.fortune(6.8))
                .foregroundStyle(FortuneTheme.textDim)
                .padding(.leading, 31)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
    }

    // MARK: 底部

    private var footer: some View {
        VStack(spacing: 3) {
            Text("仅供参考，不替代现实决策。")
                .font(.fortune(8, weight: .medium))
                .foregroundStyle(FortuneTheme.textDim)
            Text("数据只读 · 无网络请求")
                .font(.fortune(7))
                .foregroundStyle(FortuneTheme.textFaint)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 2)
    }
}
