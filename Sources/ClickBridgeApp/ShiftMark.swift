import AppKit

enum ShiftMark {
    // Draw around the origin in the bundle artwork’s 1024-unit coordinate space.
    static func draw(in context: CGContext, lineWidth: CGFloat, fill: (CGPath) -> Void) {
        context.saveGState()
        defer { context.restoreGState() }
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
        fill(link)
        context.setLineCap(.round)
        context.setLineWidth(lineWidth)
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
    }

    static func drawTemplate(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: 9, y: 9)
        // Align the button centers with (5, 5) and (13, 13) at menu-bar size.
        let scale = 4 * CGFloat(2).squareRoot() / 230
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        draw(in: context, lineWidth: 2 / scale) { link in
            context.addPath(link)
            context.fillPath()
            context.setBlendMode(.clear)
        }
    }

    @MainActor static let menuIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            drawTemplate(in: context)
            return true
        }
        image.isTemplate = true
        return image
    }()
}
