import CoreGraphics

enum AppMark {
    static func draw(in context: CGContext, rect: CGRect, color: CGColor) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width, y: rect.height)
        context.setStrokeColor(color)
        context.setLineWidth(0.106)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        context.move(to: CGPoint(x: 0.305, y: 0.748))
        context.addCurve(to: CGPoint(x: 0.250, y: 0.273),
                         control1: CGPoint(x: 0.145, y: 0.638), control2: CGPoint(x: 0.128, y: 0.421))
        context.addCurve(to: CGPoint(x: 0.703, y: 0.240),
                         control1: CGPoint(x: 0.369, y: 0.126), control2: CGPoint(x: 0.566, y: 0.126))

        context.move(to: CGPoint(x: 0.826, y: 0.421))
        context.addCurve(to: CGPoint(x: 0.699, y: 0.749),
                         control1: CGPoint(x: 0.863, y: 0.554), control2: CGPoint(x: 0.811, y: 0.665))

        context.move(to: CGPoint(x: 0.505, y: 0.840))
        context.addLine(to: CGPoint(x: 0.505, y: 0.555))
        context.strokePath()
    }
}
