import SwiftUI

struct VerseDrawView: View {
    let packs: [Pack]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var opened: [Pack] = []
    @State private var choosing = true
    @State private var isAdding = false
    @State private var kept: [Pack] = []
    @State private var deck: [Verse] = []
    @State private var centred: String?
    @State private var used: Set<String> = []
    @State private var frames = PouchFrames()
    @State private var arriving: (pack: Pack, from: CGRect)?
    @State private var flight: CGFloat = 0
    @State private var openness: CGFloat = 0
    @State private var spread: CGFloat = 1

    private final class PouchFrames { var byPack: [String: CGRect] = [:] }

    private static let maxPacks = 2
    private static let space = "verseDraw"

    private var stacked: [Pack] {
        packs.filter { pack in !pack.verses.isEmpty && !kept.contains(pack) }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    if choosing { stack(in: geo.size).transition(.opacity) }
                    if !opened.isEmpty {
                        table(in: geo.size)
                            .opacity(choosing ? 0 : 1)
                            .allowsHitTesting(!choosing)
                            .accessibilityHidden(choosing)
                    }
                }
                .coordinateSpace(.named(Self.space))
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                if isAdding || !choosing {
                    ToolbarItem(placement: .primaryAction) {
                        if choosing {
                            Button("Back") { withAnimation(AppMotion.content) { choosing = false } }
                        } else {
                            Button("Packs", action: putAllBack)
                                .accessibilityHint("Puts the cards away and shows every pack")
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !choosing {
                    BottomActionBar {
                        PrimaryActionButton(title: "Pick a Verse", isEnabled: !deck.isEmpty, action: pick)
                    }
                    .transition(.move(edge: .bottom))
                }
            }
        }
        .analyticsScreen(.verseDraw)
    }

    private var title: String {
        if choosing { return isAdding ? "Add a Pack" : "Choose a Pack" }
        return opened.count > 1 ? "\(opened.count) Packs" : opened.first?.shortName ?? ""
    }

    // MARK: - Stack

    private func stack(in size: CGSize) -> some View {
        let m = PouchMetrics(width: min(size.width - 2 * AppLayout.screenMargin, AppLayout.studyColumnWidth))
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(stacked) { pack in
                    Button { open(pack) } label: { shut(pack, m: m) }
                        .buttonStyle(CardButtonStyle())
                        .accessibilityLabel("\(pack.name), \(Wording.verses(pack.verses.count))")
                        .opacity(opened.contains(pack) ? 0 : 1)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: {
                            frames.byPack[pack.id] = $0
                        }
                        .padding(.bottom, pack == stacked.last ? 0 : strip(pack, m: m) - m.halfHeight)
                }
            }
            .padding(.vertical, AppLayout.screenMargin)
            .frame(maxWidth: .infinity)
        }
        .clipped()
    }

    private func strip(_ pack: Pack, m: PouchMetrics) -> CGFloat {
        m.foldGap + m.cardHeight * pack.titleDepth
    }

    private func shut(_ pack: Pack, m: PouchMetrics) -> some View {
        PouchExterior(m: m, style: PlasticStyle(colorScheme), shine: 0.35) {
            PackCover(pack: pack, cornerRadius: 2, showsShadow: false)
        }
        .shadow(color: .black.opacity(0.10), radius: 4, y: -2)
        .contentShape(Rectangle())
    }

    // MARK: - Table

    private struct Layout {
        let m: PouchMetrics
        let cardWidth: CGFloat
        let flowHeight: CGFloat
        let dockY: CGFloat
        let gap: CGFloat = AppLayout.spacing

        init(_ size: CGSize) {
            let column = min(size.width, AppLayout.studyColumnWidth)
            var card = min(column * 0.84, size.height * 0.46 * AppLayout.cardAspect)
            let pouch = PouchMetrics(width: (column - 2 * AppLayout.screenMargin - AppLayout.spacing) / 2)
            card = max(card, 1)
            m = pouch
            cardWidth = card
            flowHeight = card / AppLayout.cardAspect
            let free = max(0, size.height - flowHeight - 40 - pouch.halfHeight)
            flowTop = free * 0.4
            dockY = size.height - free * 0.25 - pouch.halfHeight / 2
        }

        let flowTop: CGFloat

        func dockX(_ i: Int, width: CGFloat) -> CGFloat {
            width / 2 + (CGFloat(i) - 0.5) * (m.pouchWidth + gap)
        }
    }

    private func table(in size: CGSize) -> some View {
        let layout = Layout(size)
        let flowCentre = layout.flowTop + layout.flowHeight / 2
        let arrivingX = layout.dockX(max(0, opened.count - 1), width: size.width)
        return ZStack {
            ForEach(Array(opened.enumerated()), id: \.element.id) { i, pack in
                docked(pack, at: CGPoint(x: layout.dockX(i, width: size.width), y: layout.dockY), m: layout.m)
            }
            if opened.count < Self.maxPacks, packs.count > opened.count {
                addPack(m: layout.m)
                    .position(x: layout.dockX(opened.count, width: size.width), y: layout.dockY)
                    .opacity(Double(spread))
            }
            VStack(spacing: 16) {
                flow(layout)
                    .frame(height: layout.flowHeight)
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .opacity(Double(spread))
            }
            .scaleEffect(1 - (1 - spread) * (1 - layout.m.cardWidth / layout.cardWidth), anchor: .init(x: 0.5, y: 0.45))
            .offset(x: (1 - spread) * (arrivingX - size.width / 2), y: (1 - spread) * (layout.dockY - flowCentre))
            .opacity(spread > 0 ? 1 : 0)
            .position(x: size.width / 2, y: flowCentre + 18)
        }
    }

    private func docked(_ pack: Pack, at centre: CGPoint, m: PouchMetrics) -> some View {
        let isArriving = arriving?.pack == pack
        let from = isArriving ? arriving?.from : nil
        let t = from == nil ? 0 : flight
        let scale = 1 + ((from?.width ?? m.pouchWidth) / m.pouchWidth - 1) * t
        return Button { putBack(pack) } label: {
            PouchScene(openness: isArriving ? openness : 0, m: m, style: PlasticStyle(colorScheme),
                       slots: PouchSlots(top: .none, bottom: .none, topEdges: 0, bottomEdges: 0),
                       face: { _ in Color.clear },
                       cover: { PackCover(pack: pack, cornerRadius: 2, showsShadow: false) })
                .frame(height: m.halfHeight)
                .offset(y: -(isArriving ? openness : 0) * m.halfHeight / 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityLabel(pack.name)
        .accessibilityHint("Puts this pack back")
        .scaleEffect(scale)
        .position(x: centre.x + ((from?.midX ?? centre.x) - centre.x) * t,
                  y: centre.y + ((from?.midY ?? centre.y) - centre.y) * t)
    }

    private func addPack(m: PouchMetrics) -> some View {
        Button {
            kept = opened
            isAdding = true
            withAnimation(AppMotion.content) { choosing = true }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "plus").font(.title3.weight(.semibold))
                Text("Add Pack").font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.accentColor)
            .frame(width: m.pouchWidth, height: m.halfHeight)
            .background(RoundedRectangle(cornerRadius: m.corner, style: .continuous)
                .strokeBorder(Color(.separator), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
    }

    // MARK: - Cards

    private var centredVerse: Verse? { deck.first { $0.srsKey == centred } }

    private var caption: String {
        guard opened.count > 1, let verse = centredVerse,
              let pack = opened.first(where: { $0.name == verse.packName }) else { return " " }
        return pack.shortName
    }

    private func flow(_ layout: Layout) -> some View {
        let byKey = Dictionary(deck.map { ($0.srsKey, $0) }, uniquingKeysWith: { a, _ in a })
        return CoverFlow(ids: deck.map(\.srsKey), selection: $centred, cardWidth: layout.cardWidth, spread: spread) { key in
            if let verse = byKey[key] {
                Button {
                    withAnimation(AppMotion.movement) { centred = key }
                } label: {
                    PouchVerseCard(verse: verse, isLearnt: false, width: layout.cardWidth) { EmptyView() }
                        .paperAppearance()
                        .listCardShadow()
                        .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle())
                .allowsHitTesting(key != centred)
                .accessibilityRemoveTraits(.isButton)
                .accessibilityLabel("\(verse.spokenHeading). \(verse.verse)")
                .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
            }
        }
        .id(opened.map(\.id))
    }

    private func step(_ change: Int) {
        guard let i = deck.firstIndex(where: { $0.srsKey == centred }), deck.indices.contains(i + change) else { return }
        centred = deck[i + change].srsKey
    }

    private func pick() {
        let identities = deck.map(\.identity)
        if used.isSuperset(of: identities) { used = [] }
        if let verse = centredVerse { used.insert(verse.identity) }
        let other = deck.indices.filter { deck[$0].srsKey != centred }
        guard let choice = VerseDraw.pick(1, from: other.map { identities[$0] }, avoiding: used).first else { return }
        let i = other[choice]
        withAnimation(AppMotion.reduceMotion ? nil : .smooth(duration: 0.8)) { centred = deck[i].srsKey }
    }

    // MARK: - Packs

    private func deal() {
        let verses = opened.flatMap(\.verses)
        deck = VerseDraw.pick(verses.count, from: verses.map(\.identity)).map { verses[$0] }
        centred = deck.isEmpty ? nil : deck[deck.count / 2].srsKey
        used = []
    }

    private func open(_ pack: Pack) {
        let origin = frames.byPack[pack.id]
        opened.append(pack)
        deal()
        HapticEngine.soft()
        guard !AppMotion.reduceMotion, let origin else {
            withAnimation(AppMotion.content) { choosing = false }
            return
        }
        arriving = (pack, origin)
        flight = 1
        spread = 0
        openness = 0
        Task { @MainActor in
            await Task.yield()
            withAnimation(.smooth(duration: 0.34)) {
                choosing = false
                flight = 0
            }
            withAnimation(.smooth(duration: 0.3).delay(0.12)) { openness = 1 }
            withAnimation(.smooth(duration: 0.4).delay(0.32)) { spread = 1 }
            try? await Task.sleep(for: .seconds(0.62))
            withAnimation(.smooth(duration: 0.3)) { openness = 0 }
        }
    }

    private func putBack(_ pack: Pack) {
        guard opened.count > 1 else { return putAllBack() }
        arriving = nil
        withAnimation(AppMotion.content) {
            opened.removeAll { $0 == pack }
            deal()
        }
    }

    private func putAllBack() {
        withAnimation(AppMotion.content) {
            choosing = true
            isAdding = false
            kept = []
            opened = []
            arriving = nil
            deck = []
            centred = nil
        }
    }
}

private extension Pack {
    @MainActor var titleDepth: CGFloat {
        if name == "TMS 60" { return 0.62 }
        return name.hasPrefix("TMS 180") || name == FavoritesStore.packName ? 0.46 : 0.27
    }
}
