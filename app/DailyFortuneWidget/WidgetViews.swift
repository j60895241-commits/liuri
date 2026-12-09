import SwiftUI

// MARK: - 小组件条目

struct FortuneEntry {
    let date: Date
    let key: String
    let today: FortuneDay?
    let window: [FortuneDay]
    let isPlaceholder: Bool

    static func build(date: Date, key: String, days: [FortuneDay], placeholder: Bool = false) -> FortuneEntry {
        guard let index = days.firstIndex(where: { $0.date == key }) else {
            return FortuneEntry(date: date, key: key, today: nil, window: [], isPlaceholder: placeholder)
        }
        let end = min(index + 7, days.count)
        return FortuneEntry(
            date: date,
            key: key,
            today: days[index],
            window: Array(days[index..<end]),
            isPlaceholder: placeholder
        )
    }

    static var sample: FortuneEntry {
        let days = FortuneSample.days
        return FortuneEntry(date: Date(), key: days[0].date, today: days[0], window: days, isPlaceholder: true)
    }
}

enum FortuneSample {
    // 预览用中性示例，不含任何真实命盘信息；等级词统一为界面口径。
    static let days: [FortuneDay] = [
        FortuneDay(date: "2026-03-02", ganzhi: "乙丑", score: 3.2, level: "平稳", tag: "正官", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-03", ganzhi: "丙寅", score: 3.6, level: "小顺", tag: "偏印", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-04", ganzhi: "丁卯", score: 4.1, level: "顺遂", tag: "正印", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-05", ganzhi: "己巳", score: 2.6, level: "需蓄力", tag: "劫财", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-06", ganzhi: "庚午", score: 2.1, level: "宜收敛", tag: "食神", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-07", ganzhi: "辛未", score: 1.8, level: "起伏大", tag: "伤官", monthGz: "丙寅"),
        FortuneDay(date: "2026-03-08", ganzhi: "壬申", score: 4.6, level: "大顺", tag: "偏财", monthGz: "丙寅")
    ]
}

// MARK: - 小尺寸

struct SmallFortuneView: View {
    let entry: FortuneEntry

    private var day: FortuneDay? { entry.today }
    private var band: FortuneBand { FortuneBand.from(day?.score) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text("流日")
                    .font(.fortune(9, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(FortuneTheme.gold)
                Spacer(minLength: 2)
                Text(day.map { "\($0.weekdayShort) \($0.shortDateLabel)" } ?? "数据未覆盖")
                    .font(.fortune(7.5))
                    .foregroundStyle(FortuneTheme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 2)

            Text(day?.ganzhi ?? "—")
                .font(.ganzhi(22, weight: .semibold))
                .foregroundStyle(FortuneTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("流月 \(day?.monthGz ?? "—")")
                .font(.fortune(7.5, weight: .medium))
                .foregroundStyle(FortuneTheme.teal.opacity(0.9))
                .padding(.top, 1)

            Spacer(minLength: 3)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(FortuneScale.scoreText(day?.score))
                    .font(.fortune(32, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FortuneTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("/5.0")
                    .font(.fortune(8, weight: .medium))
                    .foregroundStyle(FortuneTheme.textDim)
                Spacer(minLength: 2)
                Text(day?.level ?? "—")
                    .font(.fortune(12, weight: .bold))
                    .foregroundStyle(band.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }

            HStack(spacing: 4) {
                Text(day?.tag ?? "—")
                    .font(.fortune(8.5, weight: .semibold))
                    .foregroundStyle(FortuneTheme.gold)
                    .lineLimit(1)
                Text("· \(band.hint)")
                    .font(.fortune(7.5))
                    .foregroundStyle(FortuneTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 1)
            }
            .padding(.top, 2)

            Spacer(minLength: 3)

            HStack {
                Spacer(minLength: 0)
                Text("仅供参考")
                    .font(.fortune(6.5))
                    .foregroundStyle(FortuneTheme.textFaint)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - 中尺寸

struct MediumFortuneView: View {
    let entry: FortuneEntry

    private var day: FortuneDay? { entry.today }
    private var band: FortuneBand { FortuneBand.from(day?.score) }
    private var futureDays: [FortuneDay] {
        Array(entry.window.dropFirst().prefix(6))
    }

    var body: some View {
        HStack(spacing: 0) {
            todayPanel
                .frame(width: 102, alignment: .leading)

            Rectangle()
                .fill(FortuneTheme.line)
                .frame(width: 0.5)
                .padding(.vertical, 2)

            futurePanel
                .padding(.leading, 9)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var todayPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                Text("流日")
                    .font(.fortune(8.5, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(FortuneTheme.gold)
                Spacer(minLength: 2)
                Circle()
                    .fill(FortuneTheme.teal.opacity(0.9))
                    .frame(width: 4, height: 4)
            }

            Text(day?.dateLabel ?? "数据未覆盖")
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.textDim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 2)

            Spacer(minLength: 2)

            Text(day?.ganzhi ?? "—")
                .font(.ganzhi(17, weight: .semibold))
                .foregroundStyle(FortuneTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(FortuneScale.scoreText(day?.score))
                    .font(.fortune(27, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FortuneTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("/5.0")
                    .font(.fortune(7.5, weight: .medium))
                    .foregroundStyle(FortuneTheme.textDim)
            }

            HStack(spacing: 4) {
                Text(day?.level ?? "—")
                    .font(.fortune(9.5, weight: .bold))
                    .foregroundStyle(band.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(day?.tag ?? "—")
                    .font(.fortune(8, weight: .semibold))
                    .foregroundStyle(FortuneTheme.gold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Text("流月 \(day?.monthGz ?? "—")")
                .font(.fortune(7.5))
                .foregroundStyle(FortuneTheme.teal.opacity(0.85))
                .padding(.top, 1)

            Spacer(minLength: 0)

            Text("仅供参考")
                .font(.fortune(6.2))
                .foregroundStyle(FortuneTheme.textFaint)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    private var futurePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("未来 6 天")
                    .font(.fortune(7.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(FortuneTheme.textDim)
                Spacer(minLength: 4)
                Text("评分 1–5")
                    .font(.fortune(6.8))
                    .foregroundStyle(FortuneTheme.textFaint)
            }

            Spacer(minLength: 3)

            if futureDays.isEmpty {
                Text("暂无后续数据")
                    .font(.fortune(8))
                    .foregroundStyle(FortuneTheme.textDim)
                    .frame(maxHeight: .infinity)
            } else {
                FortuneTrendChart(
                    days: futureDays,
                    height: 48,
                    showsAxis: false,
                    lineWidth: 1.6,
                    dotSize: 5
                )

                Spacer(minLength: 3)

                HStack(alignment: .top, spacing: 0) {
                    ForEach(futureDays) { future in
                        futureColumn(future)
                    }
                }
            }

            Spacer(minLength: 0)

            Rectangle()
                .fill(FortuneTheme.line)
                .frame(height: 0.5)

            Text("运势走势，仅供参考")
                .font(.fortune(6.5))
                .foregroundStyle(FortuneTheme.textFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 3)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    private func futureColumn(_ future: FortuneDay) -> some View {
        let futureBand = FortuneBand.from(future.score)

        return VStack(spacing: 2) {
            Text(future.weekdayShort)
                .font(.fortune(7))
                .foregroundStyle(FortuneTheme.textDim)

            Text(future.ganzhi)
                .font(.ganzhi(9.5, weight: .medium))
                .foregroundStyle(FortuneTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(FortuneScale.scoreText(future.score))
                .font(.fortune(8.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(futureBand.color)
        }
        .frame(maxWidth: .infinity)
    }
}
