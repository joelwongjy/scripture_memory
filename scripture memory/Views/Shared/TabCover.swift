import SwiftUI

@MainActor
enum TabCover {
    private static var cached: (names: [String], image: UIImage)?

    static func image(for pack: Pack, next: Pack?) -> UIImage? {
        let names = [pack.name, next?.name ?? ""]
        if let cached, cached.names == names { return cached.image }
        let renderer = ImageRenderer(content: Artwork(pack: pack, next: next))
        renderer.scale = 3
        guard let image = renderer.uiImage?.withRenderingMode(.alwaysOriginal) else { return nil }
        cached = (names, image)
        return image
    }

    private struct Artwork: View {
        let pack: Pack
        let next: Pack?

        var body: some View {
            ZStack {
                Group {
                    if let next {
                        PackCover(pack: next, cornerRadius: 3, showsShadow: false)
                    } else {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color(white: 0.72))
                    }
                }
                    .frame(width: 27, height: 27 / AppLayout.cardAspect)
                    .rotationEffect(.degrees(10))
                    .offset(x: 3, y: -1)
                PackCover(pack: pack, cornerRadius: 3, showsShadow: false)
                    .frame(width: 28, height: 28 / AppLayout.cardAspect)
                    .overlay { RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(.black.opacity(0.12), lineWidth: 0.5) }
                    .rotationEffect(.degrees(-4))
                    .offset(x: -2, y: 1)
            }
            .frame(width: 36, height: 25)
        }
    }
}
