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
    context.rotate(by: .pi / 4)
    let link = CGMutablePath()
    link.move(to: CGPoint(x: -160, y: 168))
    link.addCurve(to: CGPoint(x: 160, y: 168), control1: CGPoint(x: -40, y: 118),
                  control2: CGPoint(x: 40, y: 118))
    link.addArc(center: CGPoint(x: 230, y: 0), radius: 182,
                startAngle: atan2(168, -70), endAngle: atan2(-168, -70), clockwise: true)
    link.addCurve(to: CGPoint(x: -160, y: -168), control1: CGPoint(x: 40, y: -118),
                  control2: CGPoint(x: -40, y: -118))
    link.addArc(center: CGPoint(x: -230, y: 0), radius: 182,
                startAngle: atan2(-168, 70), endAngle: atan2(168, 70), clockwise: true)
    link.closeSubpath()
    fill(link, CGColor(srgbRed: 0.08, green: 0.74, blue: 1, alpha: 1),
         CGColor(srgbRed: 0.39, green: 1, blue: 0.76, alpha: 1),
         from: CGPoint(x: -412, y: 0), to: CGPoint(x: 412, y: 0))

    context.setStrokeColor(CGColor(srgbRed: 0.04, green: 0.08, blue: 0.18, alpha: 1))
    context.setLineCap(.round)
    context.setLineWidth(pixels <= 32 ? 68 : 54)
    for x in [-230, 230] {
        context.saveGState()
        context.translateBy(x: CGFloat(x), y: 0)
        context.rotate(by: -.pi / 4)
        context.strokeLineSegments(between: [CGPoint(x: -76, y: 0), CGPoint(x: 76, y: 0)])
        if x > 0 {
            context.strokeLineSegments(between: [CGPoint(x: 0, y: -76), CGPoint(x: 0, y: 76)])
        }
        context.restoreGState()
    }
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let file = iconset.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try render(size * scale).write(to: file)
    }
}
