import SwiftUI

@MainActor
enum TabCover {
    private static var cached: (name: String, image: UIImage)?

    static func image(for pack: Pack) -> UIImage? {
        if let cached, cached.name == pack.name { return cached.image }
        let renderer = ImageRenderer(content: Artwork(pack: pack))
        renderer.scale = 3
        guard let image = renderer.uiImage?.withRenderingMode(.alwaysOriginal) else { return nil }
        cached = (pack.name, image)
        return image
    }

    private struct Artwork: View {
        let pack: Pack

        var body: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color(white: 0.72))
                    .frame(width: 27, height: 27 / AppLayout.cardAspect)
                    .rotationEffect(.degrees(10))
                    .offset(x: 3, y: -1)
                PackCover(pack: pack, cornerRadius: 3, showsShadow: false)
                    .frame(width: 28, height: 28 / AppLayout.cardAspect)
                    .overlay { RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(.white, lineWidth: 0.75) }
                    .rotationEffect(.degrees(-4))
                    .offset(x: -2, y: 1)
            }
            .frame(width: 36, height: 25)
        }
    }
}
