import SwiftUI
import CloudieCore

/// Brand palette shared by the app icon, stamp and brand kit.
enum Brand {
    // Sampled from the brand kit's primary app icon.
    static let skyTop = Color(red: 0.47, green: 0.91, blue: 0.95)
    static let skyBottom = Color(red: 0.29, green: 0.68, blue: 0.98)
    static let navyTop = Color(red: 0.14, green: 0.30, blue: 0.52)
    static let navyBottom = Color(red: 0.05, green: 0.13, blue: 0.30)
}

/// macOS app icon on a 1024pt canvas: an 824pt squircle tile with a soft shadow and the cloud mascot.
public struct AppIconArt: View {
    let dark: Bool
    public init(dark: Bool = false) { self.dark = dark }

    public var body: some View {
        let tile: CGFloat = 824
        let shape = RoundedRectangle(cornerRadius: tile * 0.2237, style: .continuous)
        ZStack {
            shape
                .fill(LinearGradient(colors: dark ? [Brand.navyTop, Brand.navyBottom] : [Brand.skyTop, Brand.skyBottom],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: tile, height: tile)
                .overlay(
                    shape.fill(LinearGradient(colors: [.white.opacity(0.12), .clear],
                                              startPoint: .top, endPoint: .center))
                        .frame(width: tile, height: tile))
                .overlay(shape.strokeBorder(.white.opacity(dark ? 0.12 : 0.30), lineWidth: 3)
                            .frame(width: tile, height: tile))
                .shadow(color: .black.opacity(0.18), radius: 22, y: 12)
            // The brand kit's cloud spans about three quarters of the tile. The drop shadow comes
            // from the silhouette alone, so the face casts no halo onto the cloud.
            let cloud = CGSize(width: 625, height: 625 * CloudShape.aspect)
            CloudShape()
                .fill(.white)
                .frame(width: cloud.width, height: cloud.height)
                .shadow(color: (dark ? Color.black : Color(red: 0.10, green: 0.35, blue: 0.65)).opacity(0.35), radius: 28, y: 20)
                .offset(y: 2)
            MascotView(faceColor: dark ? Brand.navyBottom : Color(red: 0.17, green: 0.24, blue: 0.32))
                .frame(width: cloud.width, height: cloud.height)
                .offset(y: 2)
        }
        .frame(width: 1024, height: 1024)
    }
}

/// Round sticker version of the mascot (chat avatar, about box, social).
public struct MascotStampArt: View {
    public init() {}

    public var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Brand.skyTop, Brand.skyBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 10))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
            MascotView().frame(width: 300).offset(y: -4)
        }
        .frame(width: 440, height: 440)
    }
}
