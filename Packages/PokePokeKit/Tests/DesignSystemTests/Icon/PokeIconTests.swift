import Testing
import UIKit

@testable import DesignSystem

@MainActor
struct PokeIconTests {
    @Test("every concept has its own icon, found in the system or in the package bundle", arguments: PokeIcon.allCases)
    func exists(icon: PokeIcon) {
        switch icon.source {
        case .symbol(let name): #expect(UIImage(systemName: name) != nil)
        case .asset(let name): #expect(UIImage(named: name, in: PokeIcon.assetBundle, compatibleWith: nil) != nil)
        }
        #expect(PokeIcon.allCases.filter { $0.source == icon.source } == [icon])
    }

    @Test("the robot keeps its eyes and mouth cut out")
    func robotHoles() throws {
        let image = try #require(UIImage(named: "robot", in: PokeIcon.assetBundle, compatibleWith: nil))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let size = CGSize(width: 240, height: 240)
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.withTintColor(.black).draw(in: CGRect(origin: .zero, size: size))
        }
        let pixels = try #require(drawn.cgImage)
        /// Toạ độ theo lưới 24 × 24 của path.
        func alpha(_ x: CGFloat, _ y: CGFloat) throws -> UInt8 {
            let one = try #require(pixels.cropping(to: CGRect(x: x * 10, y: y * 10, width: 1, height: 1)))
            var byte: [UInt8] = [0, 0, 0, 0]
            let context = try #require(
                CGContext(
                    data: &byte, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return byte[3]
        }
        #expect(try alpha(12, 8) > 200)  // đầu
        #expect(try alpha(9, 11.5) < 40)  // mắt trái
        #expect(try alpha(15, 11.5) < 40)  // mắt phải
        #expect(try alpha(12, 16) < 40)  // miệng
    }

    @Test("the credit gold reads on the list backgrounds and every theme's container, light and dark")
    func goldContrast() {
        func luminance(_ hex: UInt32) -> Double {
            let c = PokeColor.components(hex: hex)
            let linear = [c.red, c.green, c.blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        func contrast(_ a: UInt32, _ b: UInt32) -> Double {
            let pair = [luminance(a), luminance(b)].sorted()
            return (pair[1] + 0.05) / (pair[0] + 0.05)
        }
        let containers = PokeTheme.Kind.allCases.map { PokeTheme(kind: $0).primaryContainerHex }
        for light in [0xFFFFFF, 0xF2F2F7] + containers.map(\.light) {
            #expect(contrast(PokeColor.goldHex.light, light) >= 3, "\(String(light, radix: 16))")
        }
        for dark in [0x000000, 0x1C1C1E, 0x2C2C2E] + containers.map(\.dark) {
            #expect(contrast(PokeColor.goldHex.dark, dark) >= 3, "\(String(dark, radix: 16))")
        }
    }
}
