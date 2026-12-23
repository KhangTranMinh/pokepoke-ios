// Sinh app icon 1024×1024 (PNG, không alpha) cho 3 môi trường vào App/Assets.xcassets.
// Chạy từ gốc repo: xcrun swift scripts/make-icons.swift
// Chỉ dùng CoreGraphics + ImageIO + CoreText (không thư viện ngoài).
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32) -> CGColor {
    CGColor(
        colorSpace: space,
        components: [
            CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, 1,
        ])!
}

// Màu theo PokeColor (DesignSystem).
let primary = color(0xB8401F)
let ballTop = color(0x7A2410)
let ballBottom = color(0xFFFFFF)
let outline = color(0x2A1410)
let ribbon = color(0x1B2A41)

func render(label: String?) -> CGImage {
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let full = CGRect(x: 0, y: 0, width: size, height: size)
    ctx.setFillColor(primary)
    ctx.fill(full)

    // Pokéball: có dải thì lệch lên trái để không chạm dải.
    let centre = label == nil ? CGPoint(x: 512, y: 512) : CGPoint(x: 470, y: 570)
    let radius: CGFloat = label == nil ? 340 : 300
    let line = radius * 0.11
    let ball = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)

    ctx.saveGState()
    ctx.addEllipse(in: ball)
    ctx.clip()
    ctx.setFillColor(ballTop)
    ctx.fill(CGRect(x: ball.minX, y: centre.y, width: ball.width, height: radius))
    ctx.setFillColor(ballBottom)
    ctx.fill(CGRect(x: ball.minX, y: ball.minY, width: ball.width, height: radius))
    ctx.setFillColor(outline)
    ctx.fill(CGRect(x: ball.minX, y: centre.y - line / 2, width: ball.width, height: line))
    ctx.restoreGState()

    ctx.setStrokeColor(outline)
    ctx.setLineWidth(line)
    ctx.strokeEllipse(in: ball.insetBy(dx: line / 2, dy: line / 2))
    let button = radius * 0.30
    let buttonRect = CGRect(x: centre.x - button, y: centre.y - button, width: button * 2, height: button * 2)
    ctx.setFillColor(ballBottom)
    ctx.fillEllipse(in: buttonRect)
    ctx.strokeEllipse(in: buttonRect.insetBy(dx: line / 2, dy: line / 2))

    if let label {
        // Dải chéo góc dưới phải (hướng "/"), cắt theo khung icon.
        ctx.saveGState()
        ctx.translateBy(x: 764, y: 260)
        ctx.rotate(by: .pi / 4)
        let band = CGRect(x: -600, y: -80, width: 1200, height: 160)
        ctx.setFillColor(ribbon)
        ctx.fill(band)
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 112, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            .init(kCTFontAttributeName as String): font,
            .init(kCTForegroundColorAttributeName as String): color(0xFFFFFF),
            .init(kCTKernAttributeName as String): 8,
        ]
        let text = CTLineCreateWithAttributedString(NSAttributedString(string: label, attributes: attributes))
        let bounds = CTLineGetBoundsWithOptions(text, .useGlyphPathBounds)
        ctx.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
        CTLineDraw(text, ctx)
        ctx.restoreGState()
    }
    return ctx.makeImage()!
}

func write(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("Không ghi được \(path)") }
}

let contents = """
    {
      "images" : [
        { "filename" : "icon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
      ],
      "info" : { "author" : "xcode", "version" : 1 }
    }
    """

for (name, label) in [("AppIcon-Dev", "DEV"), ("AppIcon-QA", "QA"), ("AppIcon", nil)] as [(String, String?)] {
    let dir = "App/Assets.xcassets/\(name).appiconset"
    write(render(label: label), to: "\(dir)/icon.png")
    try contents.write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
    print("wrote \(dir)")
}
