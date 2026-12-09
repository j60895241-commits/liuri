import SwiftUI

// MARK: - 运势分档

/// 只按 score 分档、配色，描述运势强弱，不做任何外部意象类比。
enum FortuneBand: Int, CaseIterable, Hashable {
    case great = 0
    case good
    case fair
    case steady
    case strained
    case tough
    case turbulent

    static func from(_ score: Double?) -> FortuneBand {
        guard let score else { return .steady }
        if score >= 4.5 { return .great }
        if score >= 4.0 { return .good }
        if score >= 3.5 { return .fair }
        if score >= 3.0 { return .steady }
        if score >= 2.5 { return .strained }
        if score >= 2.0 { return .tough }
        return .turbulent
    }

    var color: Color {
        switch self {
        case .great: return Color(fortuneHex: 0xE8C36A)
        case .good: return Color(fortuneHex: 0xD9A94C)
        case .fair: return Color(fortuneHex: 0x49C6D4)
        case .steady: return Color(fortuneHex: 0x8FA3A0)
        case .strained: return Color(fortuneHex: 0xE0A33E)
        case .tough: return Color(fortuneHex: 0xE07A3C)
        case .turbulent: return Color(fortuneHex: 0xE05A3C)
        }
    }

    /// 与数据里的 level 同口径的等级文案。
    var tone: String {
        switch self {
        case .great: return "大顺"
        case .good: return "顺遂"
        case .fair: return "小顺"
        case .steady: return "平稳"
        case .strained: return "需蓄力"
        case .tough: return "宜收敛"
        case .turbulent: return "起伏大"
        }
    }

    /// 每个档位的一句方向，替代表层文案里的空话。
    var hint: String {
        switch self {
        case .great: return "宜主动出击"
        case .good: return "顺势推进"
        case .fair: return "稳中有进"
        case .steady: return "平中求稳"
        case .strained: return "宜缓不宜急"
        case .tough: return "少动多守"
        case .turbulent: return "收敛守成"
        }
    }
}

// MARK: - 用神状态

/// v3 用神三态：到位 / 受制 / 平。只负责展示文案与配色，缺省时不显示。
enum FortuneUseGod {
    static func label(for state: String?) -> String? {
        guard let raw = state?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        switch raw {
        case "到位": return "用神到位"
        case "受制": return "用神受制"
        case "平": return "用神平"
        default: return raw
        }
    }

    static func tint(for state: String?) -> Color {
        switch state?.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "到位": return FortuneTheme.teal
        case "受制": return FortuneTheme.goldSoft
        default: return FortuneTheme.textSecondary
        }
    }
}

/// 与十神 tag 同款的小标签，只用于展示「用神到位 / 受制 / 平」。
struct UseGodTag: View {
    let state: String?
    var compact: Bool = false

    var body: some View {
        if let label = FortuneUseGod.label(for: state) {
            let tint = FortuneUseGod.tint(for: state)
            Text(label)
                .font(.fortune(compact ? 7.5 : 8.5, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 6)
                .padding(.vertical, compact ? 1.5 : 2)
                .background(Capsule().fill(tint.opacity(0.12)))
                .overlay(Capsule().strokeBorder(tint.opacity(0.35), lineWidth: 0.6))
                .lineLimit(1)
        }
    }
}

enum FortuneScale {
    /// 评分刻度固定为 1.0–5.0。
    static let low = 1.0
    static let high = 5.0

    static func scoreText(_ score: Double?, digits: Int = 1) -> String {
        guard let score else { return "—" }
        return String(format: "%.\(digits)f", score)
    }

    static func clamp(_ score: Double) -> Double {
        min(max(score, low), high)
    }

    /// score 在 1.0–5.0 之间的归一化位置（0…1）。
    static func fraction(_ score: Double) -> CGFloat {
        CGFloat((clamp(score) - low) / (high - low))
    }

    static func color(_ score: Double?) -> Color {
        FortuneBand.from(score).color
    }

    static func color(forLevel level: String) -> Color {
        switch level {
        case "大顺": return FortuneBand.great.color
        case "顺遂": return FortuneBand.good.color
        case "小顺": return FortuneBand.fair.color
        case "平稳": return FortuneBand.steady.color
        case "需蓄力": return FortuneBand.strained.color
        case "宜收敛": return FortuneBand.tough.color
        case "起伏大": return FortuneBand.turbulent.color
        default: return FortuneTheme.textSecondary
        }
    }
}

// MARK: - 走势摘要

enum FortuneTrend {
    /// 未来几天首尾对比，给出一眼可读的方向。
    static func headline(_ days: [FortuneDay]) -> String {
        guard days.count >= 2, let first = days.first, let last = days.last else { return "" }
        let delta = last.score - first.score
        if delta >= 0.6 { return "后段走高" }
        if delta <= -0.6 { return "后段走低" }
        return "整体平稳"
    }

    static func detail(_ days: [FortuneDay]) -> String {
        guard let low = days.min(by: { $0.score < $1.score }),
              let high = days.max(by: { $0.score < $1.score }) else { return "" }
        return "最高 \(high.weekdayShort) \(high.scoreText) · 最低 \(low.weekdayShort) \(low.scoreText)"
    }
}

// MARK: - 趋势图

/// App 与小组件共用的走势折线：横轴为日期，纵轴固定 1.0–5.0，点按等级着色。
struct FortuneTrendChart: View {
    let days: [FortuneDay]
    var height: CGFloat = 108
    var showsAxis: Bool = true
    var lineWidth: CGFloat = 2
    var dotSize: CGFloat = 7
    /// 传了回调后，每个数据点上方盖一个透明按钮，点图也能打开单日详情。
    var onSelect: ((FortuneDay) -> Void)? = nil

    private var axisInsetLeft: CGFloat { showsAxis ? 24 : 2 }
    private var axisInsetRight: CGFloat { showsAxis ? 12 : 2 }
    private var axisInsetTop: CGFloat { 6 }
    private var axisInsetBottom: CGFloat { showsAxis ? 25 : 2 }

    var body: some View {
        GeometryReader { geo in
            let left = axisInsetLeft
            let right = axisInsetRight
            let top = axisInsetTop
            let bottom = axisInsetBottom
            let plotWidth = max(geo.size.width - left - right, 1)
            let plotHeight = max(geo.size.height - top - bottom, 1)
            let count = max(days.count, 1)
            let step = plotWidth / CGFloat(count)
            let points = days.enumerated().map { index, day -> CGPoint in
                let x = left + step * (CGFloat(index) + 0.5)
                let y = top + plotHeight * (1 - FortuneScale.fraction(day.score))
                return CGPoint(x: x, y: y)
            }

            ZStack(alignment: .topLeading) {
                // 横向刻度线：5.0 / 4.0 / 3.0 / 2.0 / 1.0
                ForEach(0..<5, id: \.self) { tick in
                    let value = FortuneScale.high - Double(tick)
                    let y = top + plotHeight * CGFloat(tick) / 4
                    Path { path in
                        path.move(to: CGPoint(x: left, y: y))
                        path.addLine(to: CGPoint(x: left + plotWidth, y: y))
                    }
                    .stroke(
                        FortuneTheme.line.opacity(tick == 0 || tick == 4 ? 0.9 : 0.42),
                        style: StrokeStyle(
                            lineWidth: 0.5,
                            dash: tick == 0 || tick == 4 ? [] : [2, 3]
                        )
                    )

                    if showsAxis, tick == 0 || tick == 2 || tick == 4 {
                        Text(String(format: "%.1f", value))
                            .font(.fortune(7))
                            .foregroundStyle(FortuneTheme.textDim)
                            .position(x: left - 11, y: y)
                    }
                }

                // 折线下方的渐变面积
                if points.count > 1 {
                    Path { path in
                        path.move(to: CGPoint(x: points[0].x, y: top + plotHeight))
                        path.addLine(to: points[0])
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                        path.addLine(to: CGPoint(x: points[points.count - 1].x, y: top + plotHeight))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [FortuneTheme.teal.opacity(0.26), FortuneTheme.teal.opacity(0.015)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                // 折线
                if points.count > 1 {
                    Path { path in
                        path.move(to: points[0])
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                    }
                    .stroke(
                        LinearGradient(
                            colors: [FortuneTheme.gold, FortuneTheme.teal],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    )
                }

                // 数据点与横轴标签
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let point = points[index]
                    Circle()
                        .fill(FortuneBand.from(day.score).color)
                        .frame(width: dotSize, height: dotSize)
                        .overlay(
                            Circle().strokeBorder(FortuneTheme.background.opacity(0.9), lineWidth: 1.2)
                        )
                        .position(point)

                    if showsAxis {
                        Text(day.weekdayShort)
                            .font(.fortune(7.5, weight: .medium))
                            .foregroundStyle(FortuneTheme.textSecondary)
                            .position(x: point.x, y: geo.size.height - 16)
                        Text(day.shortDateLabel)
                            .font(.fortune(6.5))
                            .foregroundStyle(FortuneTheme.textDim)
                            .position(x: point.x, y: geo.size.height - 7)
                    }
                }

                // 可点的数据点热区：只覆盖点附近，不挡折线与刻度。
                if let onSelect {
                    ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                        Button {
                            onSelect(day)
                        } label: {
                            Color.clear
                                .frame(width: 26, height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: points[index].x, y: max(16, points[index].y))
                        .help("查看 \(day.monthDayLabel) 详情")
                    }
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - 小走势条

struct FortuneBucket: Identifiable, Hashable {
    let id: String
    let label: String
    let score: Double?
}

/// 概况卡里的小走势条：按周 / 按月切成若干段，柱高为段均分。
struct FortuneMiniBars: View {
    let buckets: [FortuneBucket]
    var height: CGFloat = 24
    var showsLabels: Bool = false
    var spacing: CGFloat = 3
    var maxBarWidth: CGFloat = 24

    var body: some View {
        GeometryReader { geo in
            let count = max(buckets.count, 1)
            let available = geo.size.width - spacing * CGFloat(count - 1)
            let barWidth = min(maxBarWidth, max(2, available / CGFloat(count)))

            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(buckets) { bucket in
                    VStack(spacing: 2) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                            if let score = bucket.score {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                FortuneBand.from(score).color.opacity(0.45),
                                                FortuneBand.from(score).color
                                            ],
                                            startPoint: .bottom,
                                            endPoint: .top
                                        )
                                    )
                                    .frame(height: max(3, height * max(0.10, FortuneScale.fraction(score))))
                            }
                        }
                        .frame(height: height)

                        if showsLabels {
                            Text(bucket.label)
                                .font(.fortune(5.5, weight: .medium))
                                .foregroundStyle(FortuneTheme.textDim)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                    .frame(width: barWidth)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: height + (showsLabels ? 9 : 0))
    }
}
