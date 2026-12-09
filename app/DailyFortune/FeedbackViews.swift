import SwiftUI
import AppKit

// MARK: - 今日反馈按钮

/// 今日卡片底部的「准 / 不准」：沿用十神标签的胶囊样式，只多一行。
struct FeedbackButtons: View {
    let day: FortuneDay?
    @ObservedObject var store: FeedbackStore

    var body: some View {
        VStack(spacing: 5) {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 0.5)

            HStack(spacing: 5) {
                Text("今天准吗")
                    .font(.fortune(8, weight: .medium))
                    .tracking(0.6)
                    .foregroundStyle(FortuneTheme.textDim)

                Spacer(minLength: 4)

                if let day {
                    FeedbackChip(
                        title: FeedbackStore.verdictYes,
                        selected: store.isSelected(FeedbackStore.verdictYes, for: day),
                        tint: FortuneTheme.teal
                    ) {
                        store.toggle(FeedbackStore.verdictYes, for: day)
                    }
                    .help("今天这条运势准")

                    FeedbackChip(
                        title: FeedbackStore.verdictNo,
                        selected: store.isSelected(FeedbackStore.verdictNo, for: day),
                        tint: FortuneTheme.goldSoft
                    ) {
                        store.toggle(FeedbackStore.verdictNo, for: day)
                    }
                    .help("今天这条运势不准")
                } else {
                    Text("暂无今日数据")
                        .font(.fortune(8))
                        .foregroundStyle(FortuneTheme.textFaint)
                }
            }
        }
        .padding(.top, 1)
    }
}

/// 小胶囊按钮。选中时实心，未选中时描边 + 淡底，和十神 / 用神标签同一套视觉。
struct FeedbackChip: View {
    let title: String
    let selected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 6.5, weight: .heavy))
                }
                Text(title)
                    .font(.fortune(8.5, weight: .semibold))
            }
            .foregroundStyle(selected ? Color(fortuneHex: 0x08110F) : tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule().fill(selected ? tint : tint.opacity(0.10))
            )
            .overlay(
                Capsule().strokeBorder(tint.opacity(selected ? 0 : 0.35), lineWidth: 0.6)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("反馈：\(title)")
        .accessibilityValue(selected ? "已选择" : "未选择")
    }
}

/// 记录列表里的只读徽标。
private struct FeedbackVerdictBadge: View {
    let verdict: String

    private var isYes: Bool { verdict == FeedbackStore.verdictYes }
    private var tint: Color { isYes ? FortuneTheme.teal : FortuneTheme.goldSoft }

    var body: some View {
        Text(verdict)
            .font(.fortune(8.5, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.12)))
            .overlay(Capsule().strokeBorder(tint.opacity(0.35), lineWidth: 0.6))
    }
}

// MARK: - 反馈记录 sheet

/// 菜单「反馈记录…」打开的简单 sheet：最近 30 条 + 总数 + 导出 JSONL。
struct FeedbackSheet: View {
    @ObservedObject var store: FeedbackStore

    @Environment(\.dismiss) private var dismiss
    @State private var exportMessage: String?
    @State private var exportFailed = false

    private var recent: [FeedbackEntry] { store.recent(30) }

    var body: some View {
        ZStack {
            AppBackground(accent: FortuneTheme.teal)

            VStack(spacing: 0) {
                header
                divider
                listArea
                divider
                footer
            }
        }
        .frame(width: 400, height: 560)
        .preferredColorScheme(.dark)
        .onAppear { store.load() }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text("反馈记录")
                .font(.fortune(13, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(FortuneTheme.textPrimary)

            Text("共 \(store.count) 条")
                .font(.fortune(8.5, weight: .semibold))
                .foregroundStyle(FortuneTheme.teal)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(Capsule().fill(FortuneTheme.teal.opacity(0.12)))

            Spacer(minLength: 4)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(FortuneTheme.textSecondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(FortuneTheme.panelRaised))
                    .overlay(Circle().strokeBorder(FortuneTheme.panelStroke, lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .help("关闭")
        }
        .padding(.horizontal, 14)
        .padding(.top, 13)
        .padding(.bottom, 10)
    }

    private var listArea: some View {
        Group {
            if recent.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "hand.thumbsup")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(FortuneTheme.textFaint)
                    Text("还没有反馈")
                        .font(.fortune(11, weight: .semibold))
                        .foregroundStyle(FortuneTheme.textSecondary)
                    Text("回到首页，在今日卡片上点「准」或「不准」。")
                        .font(.fortune(8.5))
                        .foregroundStyle(FortuneTheme.textDim)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(recent) { entry in
                            FeedbackRow(entry: entry)
                            Rectangle()
                                .fill(FortuneTheme.line.opacity(0.55))
                                .frame(height: 0.5)
                                .padding(.leading, 14)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("只存本机 · \(store.displayPath)")
                        .font(.fortune(7.5))
                        .foregroundStyle(FortuneTheme.textDim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let exportMessage {
                        Text(exportMessage)
                            .font(.fortune(7.5, weight: .medium))
                            .foregroundStyle(exportFailed ? FortuneTheme.goldSoft : FortuneTheme.teal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    } else {
                        Text("反馈不上传，仅用于后续权重校准")
                            .font(.fortune(7.5))
                            .foregroundStyle(FortuneTheme.textFaint)
                    }
                }

                Spacer(minLength: 4)

                Button(action: exportJSONL) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 8, weight: .bold))
                        Text("导出 JSONL")
                            .font(.fortune(9, weight: .semibold))
                    }
                    .foregroundStyle(Color(fortuneHex: 0x08110F))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(FortuneTheme.gold))
                }
                .buttonStyle(.plain)
                .disabled(store.count == 0)
                .opacity(store.count == 0 ? 0.45 : 1)
                .help("导出全部反馈到 JSONL")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 13)
    }

    private var divider: some View {
        Rectangle()
            .fill(FortuneTheme.line)
            .frame(height: 0.5)
    }

    private func exportJSONL() {
        let panel = NSSavePanel()
        panel.title = "导出反馈 JSONL"
        panel.message = "选择保存位置。反馈只来自本机，不会上传。"
        panel.nameFieldStringValue = "liuri-feedback.jsonl"
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try store.export(to: url)
            exportFailed = false
            exportMessage = "已导出：\(url.lastPathComponent)（\(store.count) 条）"
        } catch {
            exportFailed = true
            exportMessage = "导出失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 单行

private struct FeedbackRow: View {
    let entry: FeedbackEntry

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.monthDayLabel)
                    .font(.fortune(9.5, weight: .medium))
                    .foregroundStyle(FortuneTheme.textPrimary)
                Text(entry.weekdayLabel)
                    .font(.fortune(6.8))
                    .foregroundStyle(FortuneTheme.textDim)
            }
            .frame(width: 52, alignment: .leading)

            Text(entry.ganzhi)
                .font(.ganzhi(11, weight: .medium))
                .foregroundStyle(FortuneTheme.textPrimary)
                .frame(width: 34, alignment: .leading)

            Text(entry.level)
                .font(.fortune(8, weight: .semibold))
                .foregroundStyle(FortuneScale.color(forLevel: entry.level))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 46, alignment: .leading)

            Text(FortuneScale.scoreText(entry.score))
                .font(.fortune(9, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(FortuneTheme.textSecondary)
                .frame(width: 26, alignment: .trailing)

            Spacer(minLength: 4)

            FeedbackVerdictBadge(verdict: entry.verdict)
                .frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
    }
}
