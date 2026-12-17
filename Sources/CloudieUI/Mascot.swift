import SwiftUI
import AppKit
import CloudieCore

/// The cloud mascot's expression follows how much quota is used.
public enum MascotMood: Equatable, Sendable {
    case happy, neutral, worried

    public init(level: UsageLevel) {
        switch level {
        case .normal: self = .happy
        case .warning: self = .neutral
        case .critical: self = .worried
        }
    }
}

/// Cloud silhouette (union of circles on a rounded base). Draw it in a frame with aspect 1 : 0.72.
struct CloudShape: Shape {
    static let aspect: CGFloat = 0.72

    func path(in rect: CGRect) -> Path {
        let s = rect.width
        func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGRect {
            CGRect(x: rect.minX + (cx - r) * s, y: rect.minY + (cy - r) * s, width: 2 * r * s, height: 2 * r * s)
        }
        var path = Path()
        path.addEllipse(in: circle(0.27, 0.46, 0.20))
        path.addEllipse(in: circle(0.50, 0.33, 0.28))
        path.addEllipse(in: circle(0.74, 0.45, 0.21))
        path.addRoundedRect(
            in: CGRect(x: rect.minX + 0.06 * s, y: rect.minY + 0.40 * s, width: 0.88 * s, height: 0.30 * s),
            cornerSize: CGSize(width: 0.15 * s, height: 0.15 * s))
        return path
    }
}

/// Eyes and mouth as one open path; stroke it with a round cap.
struct FaceShape: Shape {
    let mood: MascotMood

    func path(in rect: CGRect) -> Path {
        let s = rect.width
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()
        // Slightly slanted eyes.
        path.move(to: pt(0.395, 0.355)); path.addLine(to: pt(0.403, 0.415))
        path.move(to: pt(0.555, 0.355)); path.addLine(to: pt(0.563, 0.415))
        switch mood {
        case .happy:
            path.move(to: pt(0.44, 0.515))
            path.addQuadCurve(to: pt(0.60, 0.495), control: pt(0.52, 0.60))
        case .neutral:
            path.move(to: pt(0.44, 0.535)); path.addLine(to: pt(0.59, 0.535))
        case .worried:
            path.addEllipse(in: CGRect(x: rect.minX + 0.47 * s, y: rect.minY + 0.51 * s, width: 0.07 * s, height: 0.06 * s))
        }
        return path
    }
}

/// Coloured mascot (used in the app icon, brand kit and stamp).
public struct MascotView: View {
    let mood: MascotMood
    let faceColor: Color
    let fill: LinearGradient

    public init(mood: MascotMood = .happy,
                faceColor: Color = Color(red: 0.13, green: 0.24, blue: 0.42),
                fill: LinearGradient = LinearGradient(
                    colors: [.white, Color(red: 0.84, green: 0.92, blue: 0.99)],
                    startPoint: .top, endPoint: .bottom)) {
        self.mood = mood
        self.faceColor = faceColor
        self.fill = fill
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                CloudShape().fill(fill)
                FaceShape(mood: mood)
                    .stroke(faceColor, style: StrokeStyle(lineWidth: w * 0.042, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(1 / CloudShape.aspect, contentMode: .fit)
    }
}

/// Monochrome mascot for the menu bar: solid cloud, face cut out, so macOS can tint it.
struct MascotGlyph: View {
    let mood: MascotMood

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                CloudShape().fill(.black)
                FaceShape(mood: mood)
                    .stroke(.black, style: StrokeStyle(lineWidth: w * 0.055, lineCap: .round, lineJoin: .round))
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
        }
        .aspectRatio(1 / CloudShape.aspect, contentMode: .fit)
    }
}

/// Menu bar artwork: the mascot with a thought-bubble above-right holding the usage percent.
public struct MenuBarMark: View {
    public static let size = CGSize(width: 38, height: 22)

    let text: String
    let mood: MascotMood

    public init(text: String, mood: MascotMood) {
        self.text = text
        self.mood = mood
    }

    public var body: some View {
        let bubble = RoundedRectangle(cornerRadius: 5, style: .continuous)
        ZStack(alignment: .topLeading) {
            MascotGlyph(mood: mood)
                .frame(width: 24, height: 24 * CloudShape.aspect)
                .offset(x: 0, y: 4.7)
            // Halo: carve a gap around the bubble so it does not fuse with the cloud.
            bubble
                .fill(.black)
                .frame(width: 25, height: 14)
                .offset(x: 12.5, y: -1.5)
                .blendMode(.destinationOut)
            // Outlined bubble keeps the percent readable without outweighing the mascot.
            bubble
                .strokeBorder(.black, lineWidth: 1.3)
                .frame(width: 22, height: 11)
                .offset(x: 16, y: 0)
            Text(text)
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(width: 19, height: 11)
                .offset(x: 17.5, y: 0)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .compositingGroup()
    }
}

/// Renders menu bar artwork to a template NSImage (macOS tints it for light/dark menu bars).
@MainActor
public enum MenuBarIcon {
    private static var cache: [String: NSImage] = [:]

    public static func image(percent: Int?, level: UsageLevel) -> NSImage {
        let text = percent.map { "\($0)%" } ?? "--"
        let mood = MascotMood(level: level)
        let key = "\(text)-\(mood)"
        if let cached = cache[key] { return cached }

        let renderer = ImageRenderer(content: MenuBarMark(text: text, mood: mood))
        renderer.scale = 3
        let image: NSImage
        if let cg = renderer.cgImage {
            image = NSImage(cgImage: cg, size: MenuBarMark.size)
        } else {
            image = NSImage(systemSymbolName: "cloud", accessibilityDescription: "Usage") ?? NSImage()
        }
        image.isTemplate = true
        image.accessibilityDescription = percent.map { "Usage \($0) percent" } ?? "Usage unavailable"
        cache[key] = image
        return image
    }
}

/// Provider marks drawn from shapes so they are optically centred by construction.
struct ClaudeMark: View {
    var color: Color
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .frame(width: side * 0.17, height: side)
                        .rotationEffect(.degrees(Double(index) * 45))
                }
            }
            .foregroundStyle(color)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

struct SparkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.26
        var path = Path()
        for i in 0..<8 {
            let angle = Double(i) * .pi / 4 - .pi / 2
            let r = i.isMultiple(of: 2) ? outer : inner
            let p = CGPoint(x: c.x + CGFloat(cos(angle)) * r, y: c.y + CGFloat(sin(angle)) * r)
            i == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        path.closeSubpath()
        return path
    }
}

struct ProviderMark: View {
    let provider: ProviderID
    var body: some View {
        switch provider {
        case .claude:
            ClaudeMark(color: provider.accent)
        case .antigravity:
            SparkShape()
                .fill(provider.accent)
                .overlay(SparkShape().stroke(provider.accent, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round)))
        }
    }
}
