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

/// Cloud silhouette traced from the brand kit's primary app icon: a big lobe right of centre,
/// a smaller lobe up-left, side lobes left and right, and three soft bumps along the bottom.
/// A union of circles over a filler rect that stays inside them, so the outline has no kinks.
/// Draw it in a frame with aspect 1 : 0.77 (width : height).
struct CloudShape: Shape {
    static let aspect: CGFloat = 0.77

    /// Lobes as (centre x, centre y, radius), in units of the frame width.
    static let lobes: [(CGFloat, CGFloat, CGFloat)] = [
        (0.58, 0.255, 0.255),  // big top lobe
        (0.27, 0.265, 0.150),  // upper left
        (0.15, 0.500, 0.150),  // left
        (0.83, 0.420, 0.170),  // right
        (0.32, 0.605, 0.160),  // bottom left
        (0.55, 0.620, 0.150),  // bottom middle
        (0.79, 0.570, 0.140),  // bottom right
    ]

    func path(in rect: CGRect) -> Path {
        let s = rect.width
        var path = Path()
        for (cx, cy, r) in Self.lobes {
            path.addEllipse(in: CGRect(x: rect.minX + (cx - r) * s, y: rect.minY + (cy - r) * s,
                                       width: 2 * r * s, height: 2 * r * s))
        }
        path.addRect(CGRect(x: rect.minX + 0.15 * s, y: rect.minY + 0.30 * s, width: 0.68 * s, height: 0.32 * s))
        return path
    }
}

/// Simpler silhouette for the menu bar, like the brand kit's menu bar icon: four lobes on a
/// flat, rounded base. The bottom bumps of CloudShape turn into noise at 21pt.
struct MenuBarCloudShape: Shape {
    static let aspect: CGFloat = 0.74

    func path(in rect: CGRect) -> Path {
        let s = rect.width
        func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGRect {
            CGRect(x: rect.minX + (cx - r) * s, y: rect.minY + (cy - r) * s, width: 2 * r * s, height: 2 * r * s)
        }
        var path = Path()
        path.addEllipse(in: circle(0.17, 0.57, 0.17))
        path.addEllipse(in: circle(0.31, 0.31, 0.17))
        path.addEllipse(in: circle(0.54, 0.28, 0.28))
        path.addEllipse(in: circle(0.79, 0.535, 0.205))
        path.addRect(CGRect(x: rect.minX + 0.17 * s, y: rect.minY + 0.42 * s, width: 0.62 * s, height: 0.32 * s))
        return path
    }
}

/// Eyes and mouth as one open path; stroke it with a round cap. Matches the brand kit: two
/// short strokes leaning slightly right, and a lopsided smile that starts under the right eye
/// and hooks up to the right.
struct FaceShape: Shape {
    let mood: MascotMood

    func path(in rect: CGRect) -> Path {
        let s = rect.width
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()
        path.move(to: pt(0.388, 0.305)); path.addLine(to: pt(0.382, 0.368))
        path.move(to: pt(0.505, 0.303)); path.addLine(to: pt(0.499, 0.366))
        switch mood {
        case .happy:
            path.move(to: pt(0.464, 0.508))
            path.addQuadCurve(to: pt(0.644, 0.396), control: pt(0.600, 0.545))
        case .neutral:
            // Flat, slightly tilted line: "hmm, that's a lot".
            path.move(to: pt(0.455, 0.470)); path.addLine(to: pt(0.640, 0.452))
        case .worried:
            // Small open mouth: "almost out".
            path.addEllipse(in: CGRect(x: rect.minX + 0.500 * s, y: rect.minY + 0.420 * s,
                                       width: 0.095 * s, height: 0.090 * s))
        }
        return path
    }
}

/// Coloured mascot (used in the app icon, brand kit and stamp).
public struct MascotView: View {
    let mood: MascotMood
    let faceColor: Color
    let fill: LinearGradient

    /// Cool grey-blue where a puff turns away from the light.
    static let rim = Color(red: 0.80, green: 0.89, blue: 0.94)

    public init(mood: MascotMood = .happy,
                faceColor: Color = Color(red: 0.17, green: 0.24, blue: 0.32),
                fill: LinearGradient = LinearGradient(
                    colors: [.white, .white, Color(red: 0.92, green: 0.96, blue: 0.99)],
                    startPoint: .top, endPoint: .bottom)) {
        self.mood = mood
        self.faceColor = faceColor
        self.fill = fill
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                // Inner shadows follow only the outer silhouette (a stroke would also trace where
                // the lobe circles overlap). A soft rim all round plus a stronger one underneath
                // makes the cloud look puffy and lit from above, like the brand kit.
                CloudShape().fill(
                    fill.shadow(.inner(color: Self.rim, radius: w * 0.025))
                        .shadow(.inner(color: Self.rim, radius: w * 0.04, x: 0, y: -w * 0.035)))
                FaceShape(mood: mood)
                    .stroke(faceColor, style: StrokeStyle(lineWidth: w * 0.032, lineCap: .round, lineJoin: .round))
            }
            .clipShape(CloudShape())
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
                MenuBarCloudShape().fill(.black)
                // At 21pt the face drawn at app-icon scale is too small to tell the moods apart,
                // so enlarge it and centre it on the cloud's body.
                FaceShape(mood: mood)
                    .stroke(.black, style: StrokeStyle(lineWidth: w * 0.05, lineCap: .round, lineJoin: .round))
                    .scaleEffect(1.35, anchor: UnitPoint(x: 0.52, y: 0.55))
                    .offset(x: -w * 0.02, y: w * 0.045)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
        }
        .aspectRatio(1 / MenuBarCloudShape.aspect, contentMode: .fit)
    }
}

/// Menu bar artwork: the mascot with the usage percent beside it. Drawn in black only;
/// MenuBarIcon turns it into a template image, so macOS tints it for any menu bar.
public struct MenuBarMark: View {
    public static let height: CGFloat = 22

    let percent: Int?
    let mood: MascotMood

    public init(percent: Int?, mood: MascotMood) {
        self.percent = percent
        self.mood = mood
    }

    public var body: some View {
        HStack(spacing: 3) {
            MascotGlyph(mood: mood)
                .frame(width: 21, height: 21 * MenuBarCloudShape.aspect)
            Text(percent.map { "\($0)%" } ?? "--")
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .fixedSize()
        }
        // 3.5pt of clear space each side (with the glyphs' own bearings) matches the gaps
        // macOS leaves between system menu bar icons; 2pt looked crowded next to them.
        .padding(.horizontal, 2.5)
        .frame(height: Self.height)
        .foregroundStyle(.black)
        .compositingGroup()
    }
}

/// Renders menu bar artwork to a template NSImage (macOS tints it for light/dark menu bars).
@MainActor
public enum MenuBarIcon {
    private static var cache: [String: NSImage] = [:]
    private static let scale: CGFloat = 3

    public static func image(percent: Int?, level: UsageLevel) -> NSImage {
        let mood = MascotMood(level: level)
        let key = "\(percent.map(String.init) ?? "--")-\(mood)"
        if let cached = cache[key] { return cached }

        let renderer = ImageRenderer(content: MenuBarMark(percent: percent, mood: mood))
        renderer.scale = scale
        let image: NSImage
        if let cg = renderer.cgImage {
            // Width follows the text ("5%" vs "100%"), so the status item hugs the artwork.
            image = NSImage(cgImage: cg, size: CGSize(width: CGFloat(cg.width) / scale,
                                                      height: CGFloat(cg.height) / scale))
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
        case .codex:
            Image(systemName: "terminal.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(provider.accent)
        }
    }
}
