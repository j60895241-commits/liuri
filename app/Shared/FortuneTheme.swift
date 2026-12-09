import SwiftUI

// MARK: - 深色底 + 金 / 青点缀

enum FortuneTheme {
    static let background = Color(fortuneHex: 0x05090D)
    static let backgroundTop = Color(fortuneHex: 0x0B141A)
    static let panel = Color(fortuneHex: 0x0D171D)
    static let panelRaised = Color(fortuneHex: 0x111F26)
    static let line = Color(fortuneHex: 0x1F3037)
    static let panelStroke = Color(fortuneHex: 0x24373F)

    static let gold = Color(fortuneHex: 0xE8C36A)
    static let goldSoft = Color(fortuneHex: 0xD9A94C)
    static let teal = Color(fortuneHex: 0x49C6D4)

    static let textPrimary = Color(fortuneHex: 0xF2EDE1)
    static let textSecondary = Color(fortuneHex: 0xA6B3B1)
    static let textDim = Color(fortuneHex: 0x667874)
    static let textFaint = Color(fortuneHex: 0x3E4C4A)

    /// 统一走评分分档配色。
    static func scoreColor(_ score: Double?) -> Color {
        FortuneBand.from(score).color
    }
}

extension Color {
    init(fortuneHex hex: UInt32, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

extension Font {
    /// 等宽字体：干支、日期数字用，保证 7 日走势对齐。
    static func ganzhi(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// 圆润字体：大号评分与标题用。
    static func fortune(_ size: CGFloat, weight: Font.Weight = .regular, rounded: Bool = true) -> Font {
        .system(size: size, weight: weight, design: rounded ? .rounded : .default)
    }
}

// MARK: - 深色底

/// 容器 App 背景：深色底 + 由今日等级染色的柔光。
struct AppBackground: View {
    var accent: Color = FortuneTheme.teal

    var body: some View {
        ZStack {
            FortuneTheme.background
            LinearGradient(
                colors: [FortuneTheme.backgroundTop, FortuneTheme.background],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [accent.opacity(0.30), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 420
            )
            RadialGradient(
                colors: [FortuneTheme.gold.opacity(0.10), .clear],
                center: .bottomLeading,
                startRadius: 0,
                endRadius: 360
            )
            RadialGradient(
                colors: [FortuneTheme.teal.opacity(0.10), .clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 340
            )
        }
        .ignoresSafeArea()
    }
}

/// 小组件统一背景：深色底 + 今日等级染色 + 金/青点缀。
struct WidgetBackground: View {
    var accent: Color = FortuneTheme.teal

    var body: some View {
        ZStack {
            FortuneTheme.background
            LinearGradient(
                colors: [Color(fortuneHex: 0x0B161C), Color(fortuneHex: 0x05080A)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [accent.opacity(0.32), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 190
            )
            RadialGradient(
                colors: [FortuneTheme.gold.opacity(0.08), .clear],
                center: .bottomLeading,
                startRadius: 0,
                endRadius: 150
            )
            RadialGradient(
                colors: [FortuneTheme.teal.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 150
            )
            LinearGradient(
                colors: [.clear, Color(fortuneHex: 0x000000).opacity(0.22)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}
