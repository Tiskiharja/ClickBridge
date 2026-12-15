// Render the two shift buttons as a single bicycle chain link.
import AppKit

let iconset = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

func render(_ pixels: Int) -> Data {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                            bytesPerRow: 0, space: rgb,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) / 1024
    context.scaleBy(x: scale, y: scale)

    func fill(_ path: CGPath, _ top: CGColor, _ bottom: CGColor, from start: CGPoint, to end: CGPoint) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        let gradient = CGGradient(colorsSpace: rgb, colors: [top, bottom] as CFArray, locations: nil)!
        context.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 188, cornerHeight: 188, transform: nil)
    context.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 20 * scale,
                      color: CGColor(gray: 0, alpha: 0.3))
    context.addPath(tile)
    context.fillPath()
    context.setShadow(offset: .zero, blur: 0, color: nil)
    fill(tile, CGColor(srgbRed: 0.17, green: 0.25, blue: 0.44, alpha: 1),
         CGColor(srgbRed: 0.035, green: 0.055, blue: 0.15, alpha: 1), from: CGPoint(x: 0, y: 924), to: CGPoint(x: 0, y: 100))

    context.translateBy(x: 512, y: 512)
    context.setStrokeColor(CGColor(srgbRed: 0.04, green: 0.08, blue: 0.18, alpha: 1))
    ShiftMark.draw(in: context, lineWidth: pixels <= 32 ? 68 : 54) { link in
        fill(link, CGColor(srgbRed: 0.08, green: 0.74, blue: 1, alpha: 1),
             CGColor(srgbRed: 0.39, green: 1, blue: 0.76, alpha: 1),
             from: CGPoint(x: -412, y: 0), to: CGPoint(x: 412, y: 0))
    }
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

@main
enum IconGenerator {
    static func main() throws {
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let suffix = scale == 2 ? "@2x" : ""
                let file = iconset.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
                try render(size * scale).write(to: file)
            }
        }
    }
}
