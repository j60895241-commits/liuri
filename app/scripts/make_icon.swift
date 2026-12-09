import AppKit
import Foundation

// 生成 1024×1024 的暗黑金融终端风 App 图标母版。
let canvas = 1024
let image = NSImage(size: NSSize(width: canvas, height: canvas))
image.lockFocus()

guard let context = NSGraphicsContext.current?.cgContext else {
    fatalError("no graphics context")
}

let gold = NSColor(srgbRed: 0.85, green: 0.70, blue: 0.35, alpha: 1)
let teal = NSColor(srgbRed: 0.33, green: 0.78, blue: 0.72, alpha: 1)

// 圆角深色底
let inset: CGFloat = 36
let rect = CGRect(x: inset, y: inset, width: CGFloat(canvas) - inset * 2, height: CGFloat(canvas) - inset * 2)
let rounded = CGPath(
    roundedRect: rect,
    cornerWidth: 210,
    cornerHeight: 210,
    transform: nil
)
context.saveGState()
context.addPath(rounded)
context.clip()

let background = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        NSColor(srgbRed: 0.043, green: 0.078, blue: 0.071, alpha: 1).cgColor,
        NSColor(srgbRed: 0.020, green: 0.035, blue: 0.031, alpha: 1).cgColor
    ] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(
    background,
    start: CGPoint(x: 0, y: CGFloat(canvas)),
    end: CGPoint(x: CGFloat(canvas), y: 0),
    options: []
)

// 细网格
context.setStrokeColor(NSColor(srgbRed: 0.12, green: 0.22, blue: 0.18, alpha: 0.55).cgColor)
context.setLineWidth(1)
let step: CGFloat = 64
var offset: CGFloat = inset
while offset < CGFloat(canvas) - inset {
    context.move(to: CGPoint(x: offset, y: inset))
    context.addLine(to: CGPoint(x: offset, y: CGFloat(canvas) - inset))
    context.move(to: CGPoint(x: inset, y: offset))
    context.addLine(to: CGPoint(x: CGFloat(canvas) - inset, y: offset))
    offset += step
}
context.strokePath()

// 金色圆环
context.setStrokeColor(gold.withAlphaComponent(0.42).cgColor)
context.setLineWidth(5)
context.strokeEllipse(in: CGRect(x: 205, y: 205, width: 614, height: 614))
context.setStrokeColor(teal.withAlphaComponent(0.35).cgColor)
context.setLineWidth(2)
context.strokeEllipse(in: CGRect(x: 245, y: 245, width: 534, height: 534))

// 主字：日
let font = NSFont(name: "PingFangSC-Semibold", size: 500)
    ?? NSFont.systemFont(ofSize: 500, weight: .semibold)
let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center
let attributes: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: gold,
    .paragraphStyle: paragraph
]
let glyph = NSAttributedString(string: "日", attributes: attributes)
let glyphSize = glyph.size()
glyph.draw(at: NSPoint(
    x: (CGFloat(canvas) - glyphSize.width) / 2,
    y: (CGFloat(canvas) - glyphSize.height) / 2 + 18
))

// 右上角青色信号点
context.setFillColor(teal.cgColor)
context.fillEllipse(in: CGRect(x: 754, y: 754, width: 34, height: 34))

context.restoreGState()

// 外圈描边
context.addPath(rounded)
context.setStrokeColor(gold.withAlphaComponent(0.30).cgColor)
context.setLineWidth(4)
context.strokePath()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("failed to encode icon png")
}

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "DailyFortune/Assets.xcassets/AppIcon.appiconset/icon_1024.png")
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: output)
print("icon: \(output.path) (\(png.count) bytes)")
