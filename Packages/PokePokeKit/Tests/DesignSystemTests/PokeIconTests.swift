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
}
