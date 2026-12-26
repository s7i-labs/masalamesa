// swiftlint:disable identifier_name - x and y are the plain names for places in a drawing
import SwiftUI

/// The brand's drawings, after docs/brand.jpg: marigolds, chiles, leaves, tacos and samosas. Each is drawn around a
/// middle, at a size, and turned. They're only decoration, so VoiceOver skips every view here.
enum Motif {
    case marigold, chile, leaf, taco, samosa, molcajete

    func draw(in canvas: GraphicsContext, at middle: CGPoint, size: CGFloat, turned angle: Angle = .zero) {
        var canvas = canvas
        canvas.translateBy(x: middle.x, y: middle.y)
        canvas.rotate(by: angle)
        canvas.scaleBy(x: size, y: size)
        switch self {
        case .marigold: Self.marigold(canvas)
        case .chile: Self.chile(canvas)
        case .leaf: Self.leaf(canvas)
        case .taco: Self.taco(canvas)
        case .samosa: Self.samosa(canvas)
        case .molcajete: Self.molcajete(canvas)
        }
    }

    private static func marigold(_ canvas: GraphicsContext) {
        for (count, reach, color) in [(12, 1.0, Color.marigold), (10, 0.72, .saffron), (8, 0.46, .marigold)] {
            for petal in 0 ..< count {
                var turned = canvas
                turned.rotate(by: .degrees(360 / Double(count) * Double(petal)))
                let oval = CGRect(x: -reach * 0.24, y: -reach, width: reach * 0.48, height: reach * 0.62)
                let shape = Path(ellipseIn: oval)
                turned.fill(shape, with: .color(color))
                turned.stroke(shape, with: .color(.deepIndigo.opacity(0.25)), lineWidth: 0.02)
            }
            canvas.fill(circle(0, 0, reach * 0.55), with: .color(color))
        }
        canvas.fill(circle(0, 0, 0.16), with: .color(.chile))
    }

    private static func chile(_ canvas: GraphicsContext) {
        let body = Path { path in
            path.move(to: CGPoint(x: -0.62, y: -0.52))
            path.addCurve(
                to: CGPoint(x: 1, y: 0.55), control1: CGPoint(x: 0.1, y: -0.62), control2: CGPoint(x: 0.35, y: 0.5)
            )
            path.addCurve(
                to: CGPoint(x: -0.72, y: -0.1), control1: CGPoint(x: 0.1, y: 0.85), control2: CGPoint(x: -0.6, y: 0.5)
            )
            path.closeSubpath()
        }
        canvas.fill(body, with: .color(.chile))
        canvas.stroke(body, with: .color(.masa.opacity(0.6)), lineWidth: 0.04)
        let shine = Path { path in
            path.move(to: CGPoint(x: -0.42, y: -0.2))
            path.addQuadCurve(to: CGPoint(x: 0.3, y: 0.36), control: CGPoint(x: -0.2, y: 0.25))
        }
        canvas.stroke(shine, with: .color(.masa.opacity(0.8)), style: StrokeStyle(lineWidth: 0.07, lineCap: .round))
        let cap = Path(ellipseIn: CGRect(x: -0.9, y: -0.62, width: 0.42, height: 0.56))
        canvas.fill(cap, with: .color(.coriander))
        let stem = Path { path in
            path.move(to: CGPoint(x: -0.78, y: -0.45))
            path.addQuadCurve(to: CGPoint(x: -0.98, y: -0.95), control: CGPoint(x: -1, y: -0.6))
        }
        canvas.stroke(stem, with: .color(.coriander), style: StrokeStyle(lineWidth: 0.13, lineCap: .round))
    }

    /// An agave, or the leaves of coriander if you like.
    private static func leaf(_ canvas: GraphicsContext) {
        for (angle, length) in [(-74.0, 0.72), (74, 0.72), (-48, 0.92), (48, 0.92), (-22, 1.02), (22, 1.02), (0, 1.1)] {
            var turned = canvas
            turned.translateBy(x: 0, y: 0.75)
            turned.rotate(by: .degrees(angle))
            let blade = Path { path in
                path.move(to: CGPoint(x: -0.1, y: 0))
                path.addQuadCurve(to: CGPoint(x: 0, y: -1.5 * length), control: CGPoint(x: -0.3, y: -0.7 * length))
                path.addQuadCurve(to: CGPoint(x: 0.1, y: 0), control: CGPoint(x: 0.3, y: -0.7 * length))
                path.closeSubpath()
            }
            turned.fill(blade, with: .color(.coriander))
            turned.stroke(blade, with: .color(.masa.opacity(0.75)), lineWidth: 0.05)
        }
    }

    private static func taco(_ canvas: GraphicsContext) {
        func half(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
            Path { path in
                path.addArc(
                    center: CGPoint(x: x, y: y), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0),
                    clockwise: false
                )
                path.closeSubpath()
            }
        }
        canvas.fill(half(0.1, 0.45, 0.92), with: .color(.marigold))
        for index in 0 ..< 7 {
            let color = index.isMultiple(of: 2) ? Color.coriander : .chile
            let angle = Double.pi * (0.1 + 0.8 * Double(index) / 6)
            let (x, y) = (0.03 - cos(angle) * 0.8, 0.42 - sin(angle) * 0.8)
            canvas.fill(circle(x, y, 0.2), with: .color(color))
            canvas.stroke(circle(x, y, 0.2), with: .color(.masa.opacity(0.7)), lineWidth: 0.03)
        }
        let front = half(-0.04, 0.55, 0.88)
        canvas.fill(front, with: .color(.saffron))
        canvas.stroke(front, with: .color(.deepIndigo.opacity(0.35)), lineWidth: 0.035)
        for (x, y) in [(-0.4, 0.25), (0.05, -0.05), (0.38, 0.3), (-0.05, 0.35)] {
            canvas.fill(circle(x, y, 0.055), with: .color(.marigold))
        }
    }

    private static func samosa(_ canvas: GraphicsContext) {
        func corners(_ points: [CGPoint]) -> Path {
            Path { path in
                path.addLines(points)
                path.closeSubpath()
            }
        }
        let (top, left, right) = (CGPoint(x: 0.1, y: -0.85), CGPoint(x: -0.95, y: 0.6), CGPoint(x: 0.95, y: 0.7))
        let fold = CGPoint(x: 0.3, y: 0.75)
        let round = StrokeStyle(lineWidth: 0.14, lineJoin: .round)
        canvas.stroke(corners([top, left, right]), with: .color(.marigold), style: round)
        canvas.fill(corners([top, left, fold]), with: .color(.saffron))
        canvas.fill(corners([top, fold, right]), with: .color(.marigold))
        canvas.stroke(corners([top, left, fold]), with: .color(.deepIndigo.opacity(0.35)), lineWidth: 0.035)
        for (x, y) in [(-0.35, 0.35), (-0.1, 0.05), (0.05, 0.45)] {
            canvas.fill(circle(x, y, 0.05), with: .color(.marigold))
        }
    }

    /// The stone mortar of a Mexican kitchen, and near enough of an Indian one.
    private static func molcajete(_ canvas: GraphicsContext) {
        let line = GraphicsContext.Shading.color(.masa)
        let pestle = Path { path in
            path.move(to: CGPoint(x: 0.3, y: -0.2))
            path.addLine(to: CGPoint(x: 0.8, y: -0.85))
        }
        canvas.stroke(pestle, with: line, style: StrokeStyle(lineWidth: 0.38, lineCap: .round))
        canvas.stroke(pestle, with: .color(.stone), style: StrokeStyle(lineWidth: 0.28, lineCap: .round))
        for x in [-0.55, 0, 0.55] {
            let foot = Path(CGRect(x: x - 0.14, y: 0.45, width: 0.28, height: 0.5))
            canvas.fill(foot, with: .color(.stone))
            canvas.stroke(foot, with: line, lineWidth: 0.05)
        }
        let bowl = Path { path in
            path.move(to: CGPoint(x: -1, y: -0.12))
            path.addCurve(
                to: CGPoint(x: 1, y: -0.12), control1: CGPoint(x: -0.95, y: 1.02), control2: CGPoint(x: 0.95, y: 1.02)
            )
            path.closeSubpath()
        }
        canvas.fill(bowl, with: .color(.stone))
        canvas.stroke(bowl, with: line, lineWidth: 0.06)
        let rim = Path(ellipseIn: CGRect(x: -1, y: -0.36, width: 2, height: 0.48))
        canvas.fill(rim, with: .color(.stone))
        canvas.stroke(rim, with: line, lineWidth: 0.06)
        canvas.fill(Path(ellipseIn: CGRect(x: -0.76, y: -0.27, width: 1.52, height: 0.3)), with: .color(.marigold))
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}

/// Cut-paper flags on a string, the brand's papel picado with block-print colours.
struct Bunting: View {
    @Environment(\.colorScheme) private var look

    var body: some View {
        // Indigo flags would vanish on the dark paper, which is indigo too.
        let colors: [Color] = [.saffron, .chile, look == .dark ? .coriander : .deepIndigo, .marigold]
        Canvas { canvas, size in
            let count = max(3, Int((size.width / 74).rounded()))
            let step = size.width / CGFloat(count)
            for index in 0 ..< count {
                let color = colors[index % colors.count]
                let place = CGRect(x: step * CGFloat(index) + 3, y: 7, width: step - 6, height: size.height - 9)
                canvas.fill(Self.flag(in: place), with: .color(color), style: FillStyle(eoFill: true))
            }
            let string = Path { path in
                path.move(to: CGPoint(x: 0, y: 6))
                path.addLine(to: CGPoint(x: size.width, y: 6))
            }
            canvas.stroke(string, with: .color(.inkSoft), lineWidth: 2)
        }
        .frame(height: 58)
        .accessibilityHidden(true)
    }

    /// The holes are real: what's behind shows through.
    private static func flag(in place: CGRect) -> Path {
        Path { path in
            let scallops = 5
            let radius = place.width / CGFloat(scallops) / 2
            path.move(to: CGPoint(x: place.minX, y: place.minY))
            path.addLine(to: CGPoint(x: place.maxX, y: place.minY))
            path.addLine(to: CGPoint(x: place.maxX, y: place.maxY - radius))
            for index in 0 ..< scallops {
                path.addArc(
                    center: CGPoint(x: place.maxX - radius * CGFloat(2 * index + 1), y: place.maxY - radius),
                    radius: radius, startAngle: .zero, endAngle: .degrees(180), clockwise: false
                )
            }
            path.closeSubpath()
            let middle = CGPoint(x: place.midX, y: place.midY - radius / 2)
            let reach = min(place.width, place.height) * 0.27
            for petal in 0 ..< 8 {
                let turn = CGAffineTransform(translationX: middle.x, y: middle.y).rotated(by: .pi / 4 * CGFloat(petal))
                path.addEllipse(
                    in: CGRect(x: -reach * 0.17, y: -reach, width: reach * 0.34, height: reach * 0.68), transform: turn
                )
            }
            for x in [place.minX + 7, place.maxX - 7] {
                for y in [middle.y - reach, middle.y, middle.y + reach] {
                    path.addEllipse(in: CGRect(x: x - 2, y: y - 2, width: 4, height: 4))
                }
            }
        }
    }
}

/// A recipe's picture: its own drawing in a block-print repeat, with marigolds and leaves between.
struct RecipeArt: View {
    let look: Recipe.Look
    var tile: CGFloat = 76

    var body: some View {
        Canvas { canvas, size in
            canvas.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
            let columns = Int(size.width / tile) + 2
            let rows = Int(size.height / (tile * 0.62)) + 2
            for row in 0 ..< rows {
                for column in 0 ..< columns {
                    let shift: CGFloat = row.isMultiple(of: 2) ? 0 : 0.5
                    let place = CGPoint(x: (CGFloat(column) + shift) * tile, y: (CGFloat(row) + 0.4) * tile * 0.62)
                    let turned = Angle.degrees(row.isMultiple(of: 2) ? -12 : 14)
                    main.draw(in: canvas, at: place, size: tile * 0.3, turned: turned)
                    let between = CGPoint(x: place.x + tile / 2, y: place.y)
                    let other = (row + column).isMultiple(of: 2) ? others.0 : others.1
                    other.draw(in: canvas, at: between, size: tile * 0.15, turned: .degrees(Double(column) * 50))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var ground: Color {
        switch look {
        case .marigold: .deepIndigo
        case .chile, .coriander: .masa
        case .taco: .chile
        case .samosa: .coriander
        case .molcajete: .chile
        }
    }

    private var main: Motif {
        switch look {
        case .marigold: .marigold
        case .chile: .chile
        case .taco: .taco
        case .samosa: .samosa
        case .molcajete: .molcajete
        case .coriander: .leaf
        }
    }

    private var others: (Motif, Motif) {
        switch look {
        case .marigold: (.leaf, .chile)
        case .taco: (.marigold, .marigold)
        case .samosa, .molcajete: (.marigold, .chile)
        case .chile: (.marigold, .leaf)
        case .coriander: (.marigold, .chile)
        }
    }
}

/// The brand's tiger, for the happy moments and the empty ones. Never in the way of cooking.
struct Sherito: View {
    @ScaledMetric(relativeTo: .largeTitle) private var height = 190

    var body: some View {
        Image(.sherito)
            .resizable()
            .scaledToFit()
            .frame(maxHeight: min(height, 260))
            .accessibilityHidden(true)
    }
}

// swiftlint:enable identifier_name
