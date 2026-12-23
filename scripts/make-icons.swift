// Sinh app icon nhiều lớp (Icon Composer `.icon`) cho 3 môi trường: App/AppIcon{,-Dev,-QA}.icon.
// Lớp nền trong suốt 1024×1024: ball.png (dùng chung), band-dev.png, band-qa.png; màu nền khai trong icon.json.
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
let ballTop = color(0x7A2410)
let ballBottom = color(0xFFFFFF)
let outline = color(0x2A1410)
let ribbon = color(0x1B2A41)
// Hình học (toạ độ canvas gốc trên-trái, đổi sang CoreGraphics gốc dưới-trái ở dưới). Pokéball cố định ở mọi bản.
let ballCentre = CGPoint(x: 512, y: 512)
let ballRadius: CGFloat = 300
let bandTop: CGFloat = 683
let textCentreY: CGFloat = 853
let fontSize: CGFloat = 120

func newContext() -> CGContext {
    CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func renderBall() -> CGImage {
    let ctx = newContext()
    let centre = CGPoint(x: ballCentre.x, y: CGFloat(size) - ballCentre.y)
    let radius = ballRadius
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
    return ctx.makeImage()!
}

/// Dải ngang kín mép trái / phải / dưới (tràn ra ngoài canvas) + chữ trắng căn giữa phần dải nhìn thấy.
func renderBand(label: String) -> CGImage {
    let ctx = newContext()
    ctx.setFillColor(ribbon)
    ctx.fill(CGRect(x: -64, y: -64, width: CGFloat(size) + 128, height: CGFloat(size) - bandTop + 64))
    let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, fontSize, nil)
    let attributes: [NSAttributedString.Key: Any] = [
        .init(kCTFontAttributeName as String): font,
        .init(kCTForegroundColorAttributeName as String): color(0xFFFFFF),
        .init(kCTKernAttributeName as String): 8,
    ]
    let text = CTLineCreateWithAttributedString(NSAttributedString(string: label, attributes: attributes))
    let bounds = CTLineGetBoundsWithOptions(text, .useGlyphPathBounds)
    ctx.textPosition = CGPoint(x: 512 - bounds.midX, y: (CGFloat(size) - textCentreY) - bounds.midY)
    CTLineDraw(text, ctx)
    return ctx.makeImage()!
}

func write(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("Không ghi được \(path)") }
}

/// icon.json: nhóm đầu là lớp trên cùng (dải), nhóm sau là Pokéball. Nền Light / Dark khai ở đây.
func iconJSON(band: String?) -> String {
    var groups: [String] = []
    if let band {
        groups.append(
            """
                {
                  "layers" : [
                    { "image-name" : "\(band).png", "name" : "\(band)" }
                  ],
                  "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
                  "translucency" : { "enabled" : false, "value" : 0.5 }
                }
            """)
    }
    groups.append(
        """
            {
              "layers" : [
                { "image-name" : "ball.png", "name" : "ball" }
              ],
              "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
              "translucency" : { "enabled" : false, "value" : 0.5 }
            }
        """)
    return """
        {
          "fill" : { "solid" : "srgb:0.72157,0.25098,0.12157,1.00000" },
          "fill-specializations" : [
            { "appearance" : "dark", "value" : { "solid" : "srgb:0.37255,0.08235,0.00000,1.00000" } }
          ],
          "groups" : [
        \(groups.joined(separator: ",\n"))
          ],
          "supported-platforms" : { "squares" : "shared" }
        }
        """
}

let ball = renderBall()
for (name, band) in [("AppIcon-Dev", "band-dev"), ("AppIcon-QA", "band-qa"), ("AppIcon", nil)] as [(String, String?)] {
    let dir = "App/\(name).icon"
    try? FileManager.default.removeItem(atPath: dir)
    write(ball, to: "\(dir)/Assets/ball.png")
    if let band { write(renderBand(label: band == "band-dev" ? "DEV" : "QA"), to: "\(dir)/Assets/\(band).png") }
    try iconJSON(band: band).write(toFile: "\(dir)/icon.json", atomically: true, encoding: .utf8)
    print("wrote \(dir)")
}
