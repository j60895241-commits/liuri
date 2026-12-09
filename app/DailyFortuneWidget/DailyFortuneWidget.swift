import SwiftUI
import WidgetKit

// MARK: - Timeline

extension FortuneEntry: TimelineEntry {}


struct FortuneProvider: TimelineProvider {
    private let days: [FortuneDay] = FortuneDataStore.loadDays()

    func placeholder(in context: Context) -> FortuneEntry {
        days.isEmpty ? .sample : makeEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (FortuneEntry) -> Void) {
        completion(makeEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FortuneEntry>) -> Void) {
        let calendar = FortuneDate.calendar
        let start = calendar.startOfDay(for: Date())
        var entries: [FortuneEntry] = []

        // 今天起 8 天逐日刷新，凌晨换日后小组件自动切到新一天。
        for offset in 0..<8 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let displayDate: Date
            if offset == 0 {
                displayDate = Date()
            } else {
                displayDate = calendar.date(byAdding: .second, value: 30, to: day) ?? day
            }
            entries.append(makeEntry(date: displayDate))
        }

        let refresh = calendar.date(byAdding: .day, value: 8, to: start)
            ?? Date().addingTimeInterval(8 * 86_400)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func makeEntry(date: Date) -> FortuneEntry {
        let key = FortuneDate.key(from: date)
        return FortuneEntry.build(date: date, key: key, days: days)
    }
}

// MARK: - Widget

struct DailyFortuneWidget: Widget {
    let kind = "DailyFortuneWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FortuneProvider()) { entry in
            DailyFortuneWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("流日")
        .description("今日干支、评分与未来六日的运势走势，仅供参考。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct DailyFortuneWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyFortuneWidget()
    }
}

// MARK: - Entry view

struct DailyFortuneWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: FortuneEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                WidgetBackground(accent: FortuneBand.from(entry.today?.score).color)
            }
            .widgetURL(URL(string: "liuri://today"))
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium:
            MediumFortuneView(entry: entry)
        default:
            SmallFortuneView(entry: entry)
        }
    }
}
