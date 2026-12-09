import SwiftUI
import AppKit
import Foundation

@main
struct RenderPreview {
    @MainActor
    static func main() {
        _ = NSApplication.shared

        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let repoRoot: URL = FileManager.default.fileExists(
            atPath: root.appendingPathComponent("DailyFortune.xcodeproj").path
        ) ? root.deletingLastPathComponent() : root
        let widgetDaysURL = root.appendingPathComponent("DailyFortuneWidget/Resources/fortune_data.json")
        let monthYearURL = root.appendingPathComponent("DailyFortune/Resources/monthly_yearly.json")
        let adviceURL = root.appendingPathComponent("DailyFortune/Resources/fortune_advice.json")
        let dimensionsURL = root.appendingPathComponent("DailyFortune/Resources/fortune_dimensions.json")

        guard let days = decode([FortuneDay].self, from: widgetDaysURL) else {
            print("FAILED to load \(widgetDaysURL.path)")
            exit(1)
        }

        let key = FortuneDate.key(from: Date())
        let entry = FortuneEntry.build(date: Date(), key: key, days: days)
        print("preview day=\(key) data=\(entry.today?.ganzhi ?? "nil") window=\(entry.window.count)")

        let out = repoRoot.appendingPathComponent("输出/预览", isDirectory: true)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        render(
            SmallFortuneView(entry: entry)
                .frame(width: 158, height: 158)
                .background(WidgetBackground(accent: FortuneBand.from(entry.today?.score).color))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)),
            size: CGSize(width: 158, height: 158),
            to: out.appendingPathComponent("preview_small.png")
        )

        render(
            MediumFortuneView(entry: entry)
                .frame(width: 338, height: 158)
                .background(WidgetBackground(accent: FortuneBand.from(entry.today?.score).color))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)),
            size: CGSize(width: 338, height: 158),
            to: out.appendingPathComponent("preview_medium.png")
        )

        let bundle = decode(MonthlyYearlyBundle.self, from: monthYearURL)
        let advice = decode([String: String].self, from: adviceURL) ?? [:]
        let dimensions = decode([String: FortuneDimensions].self, from: dimensionsURL) ?? [:]
        let appData = FortuneAppData(
            days: days,
            months: bundle?.months ?? [],
            years: bundle?.years ?? [],
            advice: advice,
            dimensions: dimensions
        )
        print("preview months=\(appData.months.count) years=\(appData.years.count) dimensions=\(appData.dimensions.count)")

        // 预览用内存 store：不读写本机真实反馈，按钮保持未选中。
        let previewFeedback = FeedbackStore(fileURL: nil)

        // App 预览按内容的实际高度出图：新增四维后窗口内是滚动内容，
        // 用 760 高会截断本月/本年卡，预览改为完整长图，宽仍保持窗口的 400。
        // 通知开关在页脚，预览实例不申请权限、不碰系统通知中心，但要用页面同一份数据算下一次。
        let notificationPreview = NotificationScheduler(data: appData, preview: true)
        let appPreview = ContentView(
            data: appData,
            scrollable: false,
            feedback: previewFeedback,
            notifications: notificationPreview
        )
        let appHeight = max(760, measuredHeight(of: appPreview, width: 400))
        print(String(format: "preview app height=%.1f", appHeight))

        render(
            appPreview,
            size: CGSize(width: 400, height: appHeight),
            to: out.appendingPathComponent("preview_app.png")
        )

        // 反馈记录 sheet 预览：以今天为锚点，倒推几天造几条只读样例。
        // 干支按六十甲子逐日回退，保证列表里的日期与干支是对应的。
        let feedbackSamples: [FeedbackEntry] = {
            guard let todayDay = days.first(where: { $0.date == key }) ?? days.first,
                  let todayDate = FortuneDate.date(from: todayDay.date) else { return [] }
            let stems = Array("甲乙丙丁戊己庚辛壬癸")
            let branches = Array("子丑寅卯辰巳午未申酉戌亥")
            let tones: [(level: String, score: Double)] = [
                ("顺遂", 4.2), ("平稳", 3.2), ("小顺", 3.6), ("需蓄力", 2.7), ("大顺", 4.6)
            ]

            func previousGanzhi(_ gz: String, steps: Int) -> String {
                guard gz.count == 2,
                      let stem = stems.firstIndex(of: gz.first!),
                      let branch = branches.firstIndex(of: gz.last!) else { return gz }
                let s = (stem - steps % 10 + 10) % 10
                let b = (branch - steps % 12 + 12) % 12
                return "\(stems[s])\(branches[b])"
            }

            return (0..<5).map { offset in
                let date = Calendar(identifier: .gregorian)
                    .date(byAdding: .day, value: -offset, to: todayDate) ?? todayDate
                let tone = tones[offset % tones.count]
                return FeedbackEntry(
                    date: FortuneDate.key(from: date),
                    ganzhi: offset == 0 ? todayDay.ganzhi : previousGanzhi(todayDay.ganzhi, steps: offset),
                    level: tone.level,
                    score: tone.score,
                    useGodState: offset == 0 ? todayDay.useGodState : nil,
                    verdict: offset % 3 == 2 ? FeedbackStore.verdictNo : FeedbackStore.verdictYes,
                    createdAt: FeedbackEntry.iso.string(
                        from: todayDate.addingTimeInterval(Double(3600 * (5 - offset)))
                    )
                )
            }
        }()
        let feedbackPreviewStore = FeedbackStore(fileURL: nil, seed: feedbackSamples)
        print("preview feedback samples=\(feedbackSamples.count)")

        render(
            FeedbackSheet(store: feedbackPreviewStore),
            size: CGSize(width: 400, height: 560),
            to: out.appendingPathComponent("preview_feedback_sheet.png")
        )

        // 单日详情预览：取明天；明天没有数据时退回本周任意一天，保证预览图始终可出。
        let today = appData.day(on: Date())
        let detailDay = appData.upcoming(after: today, count: 1).first
            ?? appData.upcoming(after: today, count: 7).first
            ?? appData.days.first

        if let detailDay {
            let detailWidth: CGFloat = 400
            let measuredDetail = measuredHeight(
                of: DayDetailView(day: detailDay, data: appData, scrollable: false),
                width: detailWidth
            )
            let detailHeight = max(560, measuredDetail)
            print(String(format: "preview detail day=%@ measured=%.1f height=%.1f", detailDay.date, measuredDetail, detailHeight))

            render(
                DayDetailView(day: detailDay, data: appData, scrollable: false),
                size: CGSize(width: detailWidth, height: detailHeight),
                to: out.appendingPathComponent("preview_detail.png")
            )

            // 实际 sheet 尺寸（含关闭按钮），验证窗口内呈现不越界。
            render(
                DayDetailSheet(day: detailDay, data: appData, scrollable: false),
                size: CGSize(width: 400, height: 620),
                to: out.appendingPathComponent("preview_detail_sheet.png")
            )
        } else {
            print("preview detail skipped: no day data")
        }

        print("previews written to \(out.path)")
    }

    @MainActor
    static func measuredHeight<V: View>(of view: V, width: CGFloat) -> CGFloat {
        let host = NSHostingView(rootView: view.frame(width: width))
        host.layoutSubtreeIfNeeded()
        let fitting = host.fittingSize
        return max(ceil(fitting.height), 1)
    }

    static func decode<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    @MainActor
    static func render<V: View>(_ view: V, size: CGSize, to url: URL) {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        renderer.isOpaque = false

        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            print("FAILED render \(url.lastPathComponent)")
            return
        }

        do {
            try png.write(to: url)
            print("wrote \(url.lastPathComponent)  \(png.count) bytes")
        } catch {
            print("FAILED write \(url.lastPathComponent): \(error)")
        }
    }
}
