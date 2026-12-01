import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
enum GenerateIcon {
    static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    static func main() throws {
        let iconset = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
        let master = drawIcon()
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let context = canvas(size: size * scale)
                context.interpolationQuality = .high
                context.draw(master, in: CGRect(x: 0, y: 0, width: size * scale, height: size * scale))
                let suffix = scale == 1 ? "" : "@2x"
                try write(context.makeImage()!, to: iconset.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
            }
        }
        if CommandLine.arguments.count == 3 {
            try write(master, to: URL(fileURLWithPath: CommandLine.arguments[2]))
        }
    }

    private static func drawIcon() -> CGImage {
        let context = canvas(size: 1024)
        let tile = CGRect(x: 90, y: 100, width: 844, height: 844)
        let outline = CGPath(roundedRect: tile, cornerWidth: 190, cornerHeight: 190, transform: nil)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -19), blur: 39, color: color(0x42291E, alpha: 0.32))
        context.addPath(outline)
        context.setFillColor(color(0xB75641))
        context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(outline)
        context.clip()
        let clay = CGGradient(colorsSpace: colorSpace,
                             colors: [color(0xAC4937), color(0xC86B50), color(0xE3A487)] as CFArray,
                             locations: [0, 0.52, 1])!
        context.drawLinearGradient(clay, start: CGPoint(x: 820, y: 92), end: CGPoint(x: 230, y: 958),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        let glow = CGGradient(colorsSpace: colorSpace,
                             colors: [color(0xFFDCC3, alpha: 0.15), color(0xFFDCC3, alpha: 0)] as CFArray,
                             locations: [0, 1])!
        context.drawRadialGradient(glow, startCenter: CGPoint(x: 359, y: 700), startRadius: 25,
                                   endCenter: CGPoint(x: 359, y: 700), endRadius: 545,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        drawGrain(in: context, rect: tile)
        context.setStrokeColor(color(0xFFEBD6, alpha: 0.22))
        context.setLineWidth(3)
        context.addPath(CGPath(roundedRect: tile.insetBy(dx: 3, dy: 3),
                               cornerWidth: 187, cornerHeight: 187, transform: nil))
        context.strokePath()
        context.restoreGState()

        let mark = CGRect(x: 225, y: 226, width: 574, height: 574)
        context.setShadow(offset: CGSize(width: 0, height: -8), blur: 19, color: color(0x602516, alpha: 0.27))
        AppMark.draw(in: context, rect: mark, color: color(0xFFF0DC))
        return context.makeImage()!
    }

    private static func drawGrain(in context: CGContext, rect: CGRect) {
        var seed: UInt32 = 123_479
        func random() -> CGFloat {
            seed = 1_664_525 &* seed &+ 1_013_904_223
            return CGFloat(seed >> 8) / CGFloat(1 << 24)
        }
        for tint in [color(0xFFF1E1, alpha: 0.13), color(0x5F3228, alpha: 0.09)] {
            context.setFillColor(tint)
            for _ in 0..<14_000 {
                let size = 0.6 + random() * 2
                context.fillEllipse(in: CGRect(x: rect.minX + random() * rect.width,
                                               y: rect.minY + random() * rect.height,
                                               width: size, height: size))
            }
        }
    }

    private static func color(_ rgb: UInt32, alpha: CGFloat = 1) -> CGColor {
        let red = CGFloat((rgb >> 16) & 0xFF) / 255
        let green = CGFloat((rgb >> 8) & 0xFF) / 255
        let blue = CGFloat(rgb & 0xFF) / 255
        return CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    private static func canvas(size: Int) -> CGContext {
        CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    private static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }
}
