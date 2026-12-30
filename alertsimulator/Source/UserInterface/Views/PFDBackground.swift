import SwiftUI

/// The instruments, drawn **without values**: dashes, wings level. A made-up altitude or heading next to the real
/// instruments could be read by mistake.
struct PFDBackground: View {
    var body: some View {
        Canvas { context, size in
            Self.draw(in: context, size: size)
        }
        .accessibilityHidden(true)
    }

    private static func draw(in context: GraphicsContext, size: CGSize) {
        let full = PFDLayout.isFull(size)
        let horizon = size.height * 0.42
        let center = CGPoint(x: size.width * (full ? 0.36 : 0.5), y: horizon)

        context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: horizon)), with: .linearGradient(
            Gradient(colors: [Color(red: 0.08, green: 0.2, blue: 0.63), Color(red: 0.37, green: 0.53, blue: 0.85)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
        context.fill(Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)), with: .linearGradient(
            Gradient(colors: [Color(red: 0.64, green: 0.28, blue: 0.11), Color(red: 0.29, green: 0.12, blue: 0.05)]),
            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height)))
        line(context, CGPoint(x: 0, y: horizon), CGPoint(x: size.width, y: horizon))

        attitude(context, center: center, unit: min(size.width * 0.36, size.height * 0.42) / 10)
        if full {
            tape(context, CGRect(x: size.width * 0.02, y: size.height * 0.14, width: size.width * 0.085, height: size.height * 0.46), horizon: horizon, ticksAtLeft: false)
            tape(context, CGRect(x: size.width * 0.6, y: size.height * 0.14, width: size.width * 0.095, height: size.height * 0.46), horizon: horizon, ticksAtLeft: true)
            compass(context, center: CGPoint(x: center.x, y: size.height * 0.795), radius: min(size.height * 0.165, size.width * 0.19))
        }
    }

    private static func line(_ context: GraphicsContext, _ from: CGPoint, _ to: CGPoint, color: Color = .white, width: CGFloat = 2) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        context.stroke(path, with: .color(color), lineWidth: width)
    }

    private static func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    /// Clockwise from the top
    private static func point(_ center: CGPoint, _ radius: CGFloat, degrees: Double) -> CGPoint {
        let angle = degrees * .pi / 180
        return CGPoint(x: center.x + radius * sin(angle), y: center.y - radius * cos(angle))
    }

    private static func attitude(_ context: GraphicsContext, center: CGPoint, unit: CGFloat) {
        for step in -4...4 where step != 0 {
            let half = unit * (step % 2 == 0 ? 1.6 : 0.8)
            let y = center.y + CGFloat(step) * unit * 0.9
            line(context, CGPoint(x: center.x - half, y: y), CGPoint(x: center.x + half, y: y))
        }
        let radius = unit * 5
        var arc = Path()
        arc.addArc(center: center, radius: radius, startAngle: .degrees(-150), endAngle: .degrees(-30), clockwise: false)
        context.stroke(arc, with: .color(.white), lineWidth: 2)
        for degrees in [-60.0, -45, -30, -20, -10, 10, 20, 30, 45, 60] {
            let length: CGFloat = degrees.truncatingRemainder(dividingBy: 30) == 0 ? 14 : 8
            line(context, point(center, radius, degrees: degrees), point(center, radius + length, degrees: degrees))
        }
        let top = center.y - radius + 2
        context.fill(polygon([CGPoint(x: center.x, y: top), CGPoint(x: center.x + 9, y: top + 15), CGPoint(x: center.x - 9, y: top + 15)]), with: .color(.white))

        for side: CGFloat in [-1, 1] {
            let wing = polygon([center,
                                CGPoint(x: center.x + side * unit * 2.4, y: center.y + unit * 0.9),
                                CGPoint(x: center.x + side * unit * 1.3, y: center.y + unit * 0.9)])
            let bar = Path(CGRect(x: center.x + side * unit * 3.4 - unit * 0.6, y: center.y - 4, width: unit * 1.2, height: 8))
            for shape in [wing, bar] {
                context.fill(shape, with: .color(PFDStyle.caution))
                context.stroke(shape, with: .color(.black), lineWidth: 1)
            }
        }
    }

    private static func tape(_ context: GraphicsContext, _ rect: CGRect, horizon: CGFloat, ticksAtLeft: Bool) {
        context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(PFDStyle.window.opacity(0.5)))
        for index in 0..<10 {
            let y = rect.minY + rect.height * (CGFloat(index) + 0.5) / 10
            let length: CGFloat = index % 2 == 0 ? 18 : 10
            let start = ticksAtLeft ? rect.minX : rect.maxX
            line(context, CGPoint(x: start, y: y), CGPoint(x: start + (ticksAtLeft ? length : -length), y: y))
        }
        let box = CGRect(x: rect.minX + (ticksAtLeft ? 8 : -2), y: horizon - 19, width: rect.width - 6, height: 38)
        context.fill(Path(box), with: .color(PFDStyle.window))
        context.stroke(Path(box), with: .color(.white), lineWidth: 1)
        context.draw(Text("- - -").font(.system(size: 20)).foregroundStyle(.white), at: CGPoint(x: box.midX, y: box.midY))
    }

    private static func compass(_ context: GraphicsContext, center: CGPoint, radius: CGFloat) {
        let circle = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: circle), with: .color(PFDStyle.window.opacity(0.56)))
        for degrees in stride(from: 0.0, to: 360, by: 10) {
            let inner = degrees.truncatingRemainder(dividingBy: 30) == 0 ? 0.86 : 0.93
            line(context, point(center, radius, degrees: degrees), point(center, radius * inner, degrees: degrees))
        }
        let top = center.y - radius - 2
        context.fill(polygon([CGPoint(x: center.x, y: top), CGPoint(x: center.x + 8, y: top - 14), CGPoint(x: center.x - 8, y: top - 14)]), with: .color(.white))
        line(context, CGPoint(x: center.x, y: center.y - radius * 0.8), CGPoint(x: center.x, y: center.y + radius * 0.8), color: Color(red: 0.82, green: 0.12, blue: 0.77), width: 4)
        line(context, CGPoint(x: center.x, y: center.y - 12), CGPoint(x: center.x, y: center.y + 14), width: 3)
        line(context, CGPoint(x: center.x - 12, y: center.y), CGPoint(x: center.x + 12, y: center.y), width: 3)
        line(context, CGPoint(x: center.x - 6, y: center.y + 12), CGPoint(x: center.x + 6, y: center.y + 12), width: 3)
    }
}

#Preview {
    PFDBackground()
}
