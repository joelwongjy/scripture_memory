import SwiftUI

struct VerseDrawView: View {
    let packs: [Pack]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var opened: [Pack] = []
    @State private var choosing = true
    @State private var isAdding = false
    @State private var kept: [Pack] = []
    @State private var memory = DrawMemory.load()
    @State private var editing: Pack?
    @State private var deck: [Verse] = []
    @State private var centred: String?
    @State private var used: Set<String> = []
    @State private var mostPacks = 0
    @State private var picks = 0
    @State private var narrowed = false
    @State private var frames = PouchFrames()
    @State private var arriving: (pack: Pack, from: CGRect)?
    @State private var flight: CGFloat = 0
    @State private var openness: CGFloat = 0
    @State private var spread: CGFloat = 1
    @State private var dockRound = 0

    private final class PouchFrames { var byPack: [String: CGRect] = [:] }

    private static let space = "verseDraw"
    nonisolated private static let stackSpace = "verseDrawStack"

    private var stacked: [Pack] {
        packs.filter { pack in !pack.verses.isEmpty && !kept.contains(pack) }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    if choosing { stack(in: geo).transition(.opacity) }
                    if !opened.isEmpty {
                        table(in: geo.size)
                            .opacity(choosing ? 0 : 1)
                            .allowsHitTesting(!choosing)
                            .accessibilityHidden(choosing)
                    }
                }
                .coordinateSpace(.named(Self.space))
            }
            .background(AppColour.page)
            .navigationTitle(title)
            .pageBar()
            .toolbar {
                CloseBarItem(action: close)
                if isAdding || !choosing {
                    BarItem(.trailing) {
                        if choosing {
                            BarTextButton("Back") { withAnimation(AppMotion.content) { choosing = false } }
                        } else {
                            BarTextButton("Packs", action: putAllBack)
                                .accessibilityHint("Puts the cards away and shows every pack")
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !choosing {
                    BottomActionBar {
                        PrimaryActionButton(title: "Random verse", isEnabled: !deck.isEmpty, action: pick)
                    }
                    .transition(.move(edge: .bottom))
                }
            }
        }
        .analyticsScreen(.verseDraw)
        .fullScreenCover(item: $editing) { pack in
            VerseSpanSheet(pack: pack, span: Binding(get: { span(of: pack) }, set: { memory.remember($0, of: pack); memory.save(); deal() }))
                .closeHaptic()
        }
    }

    private var title: String {
        if choosing { return isAdding ? "Add a pack" : "Choose a pack" }
        return opened.count > 1 ? "\(opened.count) packs" : opened.first?.shortName ?? ""
    }

    // MARK: - Stack

    private func stack(in geo: GeometryProxy) -> some View {
        let m = PouchMetrics(width: min(geo.size.width - 2 * AppLayout.screenMargin, AppLayout.studyColumnWidth))
        let fan = StackSpread(strips: stacked.map { strip($0, m: m) }, fullHeight: m.halfHeight, spreadsAll: AppMotion.reduceMotion)
        let bottomInset = geo.safeAreaInsets.bottom
        return ScrollView {
            VStack(spacing: 0) {
                if kept.isEmpty, !lastTime.isEmpty {
                    resumeRow
                        .frame(width: m.pouchWidth)
                        .padding(.bottom, AppLayout.screenMargin)
                        .visualEffect { content, proxy in
                            content.offset(y: fan.headerOffset(Self.progress(proxy, bottomInset: bottomInset)))
                        }
                }
                ForEach(Array(stacked.enumerated()), id: \.element.id) { i, pack in
                    Button { open(pack) } label: { shut(pack, m: m) }
                        .buttonStyle(CardButtonStyle())
                        .accessibilityLabel("\(pack.name), \(Wording.verses(pack.verses.count))")
                        .opacity(opened.contains(pack) ? 0 : 1)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: {
                            frames.byPack[pack.id] = $0
                        }
                        .visualEffect { content, proxy in
                            content.offset(y: fan.offset(i, progress: Self.progress(proxy, bottomInset: bottomInset)))
                        }
                        .padding(.bottom, pack == stacked.last ? 0 : strip(pack, m: m) - m.halfHeight)
                }
            }
            .padding(.vertical, AppLayout.screenMargin)
            .padding(.bottom, fan.tail)
            .frame(maxWidth: .infinity)
            .coordinateSpace(.named(Self.stackSpace))
        }
        .contentMargins(.bottom, bottomInset, for: .automatic)
        .clipped()
        .ignoresSafeArea(.container, edges: .bottom)
    }

    nonisolated private static func progress(_ proxy: GeometryProxy, bottomInset: CGFloat) -> CGFloat {
        guard let content = proxy.bounds(of: .named(stackSpace)),
              let viewport = proxy.bounds(of: .scrollView(axis: .vertical)) else { return 0 }
        let scrolled = proxy.frame(in: .named(stackSpace)).minY - proxy.frame(in: .scrollView(axis: .vertical)).minY
        let range = content.height + bottomInset - viewport.height
        return range > 0 ? min(1, max(0, scrolled / range)) : 0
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
            let free = max(0, size.height - flowHeight - 40 - pouch.halfHeight - Self.rangeHeight)
            flowTop = free * 0.4
            dockY = size.height - free * 0.25 - Self.rangeHeight - pouch.halfHeight / 2
        }

        let flowTop: CGFloat
        static let rangeHeight: CGFloat = 44

        func dockX(_ i: Int, width: CGFloat) -> CGFloat {
            width / 2 + (CGFloat(i) - 0.5) * (m.pouchWidth + gap)
        }
    }

    private func table(in size: CGSize) -> some View {
        let layout = Layout(size)
        let flowCentre = layout.flowTop + layout.flowHeight / 2
        let trailingEdge = size.width / 2 + layout.m.pouchWidth + layout.gap / 2
        let arrivingX = trailingEdge - layout.m.pouchWidth / 2 - (canAdd ? addWidth(layout.m) + layout.gap : 0)
        return ZStack {
            dock(layout, landing: CGPoint(x: arrivingX, y: layout.dockY), width: size.width)
            VStack(spacing: 16) {
                flow(layout)
                    .frame(height: layout.flowHeight)
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(AppColour.grey)
                    .opacity(Double(spread))
            }
            .scaleEffect(1 - (1 - spread) * (1 - layout.m.cardWidth / layout.cardWidth), anchor: .init(x: 0.5, y: 0.45))
            .offset(x: (1 - spread) * (arrivingX - size.width / 2), y: (1 - spread) * (layout.dockY - flowCentre))
            .opacity(spread > 0 ? 1 : 0)
            .position(x: size.width / 2, y: flowCentre + 18)
        }
    }

    private var canAdd: Bool { packs.contains { !$0.verses.isEmpty && !opened.contains($0) } }

    private func dock(_ layout: Layout, landing: CGPoint, width: CGFloat) -> some View {
        let m = layout.m
        let headroom: CGFloat = 20
        return ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: layout.gap) {
                ForEach(opened) { pack in
                    VStack(spacing: 0) {
                        docked(pack, at: landing, m: m)
                        spanButton(pack, width: m.pouchWidth)
                            .opacity(pack == arriving?.pack ? Double(spread) : 1)
                    }
                    .frame(width: m.pouchWidth)
                    .zIndex(pack == arriving?.pack ? 1 : 0)
                }
                if canAdd { addPack(m: m).opacity(Double(spread)) }
            }
            .padding(.top, headroom)
        }
        .contentMargins(.horizontal, max(0, (width - 2 * m.pouchWidth - layout.gap) / 2), for: .scrollContent)
        .defaultScrollAnchor(.trailing)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .id(dockRound)
        .frame(height: headroom + m.halfHeight + Layout.rangeHeight)
        .position(x: width / 2, y: layout.dockY + (Layout.rangeHeight - headroom) / 2)
    }

    private func docked(_ pack: Pack, at centre: CGPoint, m: PouchMetrics) -> some View {
        let isArriving = arriving?.pack == pack
        let from = isArriving ? arriving?.from : nil
        let t = from == nil ? 0 : flight
        let scale = 1 + ((from?.width ?? m.pouchWidth) / m.pouchWidth - 1) * t
        return Button { editing = pack } label: {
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
        .accessibilityHint("Chooses which verses to draw from")
        .overlay(alignment: .topTrailing) {
            if opened.count > 1 {
                Button("Remove \(pack.shortName)", systemImage: "xmark") { putBack(pack) }
                    .buttonStyle(RoundButtonStyle(size: 30))
                    .background(AppColour.page, in: Circle().inset(by: -2))
                    .offset(x: 8, y: -10)
                    .opacity(isArriving ? Double(spread) : 1)
            }
        }
        .scaleEffect(scale)
        .offset(x: ((from?.midX ?? centre.x) - centre.x) * t, y: ((from?.midY ?? centre.y) - centre.y) * t)
    }

    private func span(of pack: Pack) -> VerseSpan { memory.span(of: pack) }

    private func spanButton(_ pack: Pack, width: CGFloat) -> some View {
        let label = span(of: pack).label(pack.number)
        return Button { editing = pack } label: {
            HStack(spacing: 6) {
                Text(label).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColour.ink)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(AppColour.quiet, in: Capsule())
            .frame(width: width, height: Layout.rangeHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pack.name), \(label)")
        .accessibilityHint("Chooses which verses to draw from")
    }

    private func addWidth(_ m: PouchMetrics) -> CGFloat { opened.count > 1 ? 64 : m.pouchWidth }

    private func addPack(m: PouchMetrics) -> some View {
        Button {
            kept = opened
            isAdding = true
            withAnimation(AppMotion.content) { choosing = true }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "plus").font(.title3.weight(.semibold))
                if opened.count < 2 { Text("Add pack").font(.subheadline.weight(.semibold)) }
            }
            .foregroundStyle(Color.accentColor)
            .frame(width: addWidth(m), height: m.halfHeight)
            .background(RoundedRectangle(cornerRadius: m.corner, style: .continuous)
                .strokeBorder(AppColour.line, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityLabel("Add pack")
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
                        .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle())
                .allowsHitTesting(key != centred)
                .accessibilityRemoveTraits(.isButton)
                .accessibilityLabel("\(verse.spokenHeading). \(verse.verse)")
                .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
            }
        }
        .id(deck.map(\.srsKey))
    }

    private func step(_ change: Int) {
        guard let i = deck.firstIndex(where: { $0.srsKey == centred }), deck.indices.contains(i + change) else { return }
        centred = deck[i + change].srsKey
    }

    private func close() {
        if mostPacks > 0 { Analytics.log(.verseDrawEnded(packs: mostPacks, picks: picks, narrowed: narrowed)) }
        dismiss()
    }

    private func pick() {
        picks += 1
        let identities = deck.map(\.identity)
        if used.isSuperset(of: identities) { used = [] }
        if let verse = centredVerse { used.insert(verse.identity) }
        let other = deck.indices.filter { deck[$0].srsKey != centred }
        guard let choice = VerseDraw.pick(1, from: other.map { identities[$0] }, avoiding: used).first else { return }
        let i = other[choice]
        withAnimation(AppMotion.reduceMotion ? nil : .smooth(duration: 0.5)) { centred = deck[i].srsKey }
    }

    // MARK: - Packs

    private func deal() {
        let verses = opened.flatMap { pack in
            let span = span(of: pack)
            return Array(pack.verses[span.first...span.last])
        }
        deck = VerseDraw.pick(verses.count, from: verses.map(\.identity)).map { verses[$0] }
        centred = deck.isEmpty ? nil : deck[deck.count / 2].srsKey
        used = []
        mostPacks = max(mostPacks, opened.count)
        narrowed = narrowed || opened.contains { !span(of: $0).isWhole }
        memory.packs = opened.map(\.name)
        memory.save()
    }

    private var lastTime: [Pack] {
        memory.packs.compactMap { name in packs.first { $0.name == name && !$0.verses.isEmpty } }
    }

    private func resume() {
        HapticEngine.soft()
        opened = lastTime
        dockRound += 1
        deal()
        withAnimation(AppMotion.content) { choosing = false }
    }

    private var resumeRow: some View {
        Button(action: resume) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Same as last time")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    if lastTime.count > 2 {
                        HStack(spacing: 6) {
                            ForEach(lastTime.prefix(4)) { PackBadge(pack: $0) }
                        }
                        Text(lastTime.map(\.shortName).joined(separator: ", "))
                            .font(.subheadline)
                            .foregroundStyle(AppColour.grey)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    } else { ForEach(lastTime) { pack in
                        HStack(spacing: 8) {
                            PackBadge(pack: pack)
                            Text(span(of: pack).isWhole ? "All of \(pack.shortName)" : "\(pack.shortName), \(span(of: pack).label(pack.number))")
                                .font(.subheadline)
                                .foregroundStyle(AppColour.grey)
                                .multilineTextAlignment(.leading)
                        }
                    } }
                }
                Spacer(minLength: 8)
                RowChevron()
            }
            .padding(.horizontal, AppLayout.panelPadding)
            .padding(.vertical, AppLayout.panelRowPadding)
            .groupedPanel()
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
    }

    private func open(_ pack: Pack) {
        let origin = frames.byPack[pack.id]
        opened.append(pack)
        dockRound += 1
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

private struct VerseSpanSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private enum End { case first, last }

    private struct Choice: Identifiable, Equatable {
        let index: Int
        let first: Int
        let last: Int
        var id: Int { index }
        var isEnd: Bool { index == first || index == last }
        var isInside: Bool { (first...last).contains(index) }
        var joinsAbove: Bool { index > first && index <= last }
        var joinsBelow: Bool { index >= first && index < last }
        var spoken: String {
            if first == last, index == first { return "From and up to" }
            if index == first { return "From" }
            if index == last { return "Up to" }
            return isInside ? "Included" : ""
        }
    }

    let pack: Pack
    @Binding var span: VerseSpan
    @State private var end = End.first
    @State private var top: Int?
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .body) private var tile = 52

    var body: some View {
        VStack(spacing: 0) {
            header
            fields
            verses
            footer
        }
        .readableColumn()
        .presentationBackground(AppColour.page)
        .onAppear { top = max(0, span.first - 1) }
    }

    private var header: some View {
        ZStack(alignment: .leading) {
            VStack(spacing: 6) {
                PackBadge(pack: pack, width: 60)
                Text(pack.shortName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 52)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            BarIconButton("Close", "xmark") { dismiss() }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private var fields: some View {
        HStack(spacing: 8) {
            field(.first)
            field(.last)
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.bottom, 12)
    }

    private func field(_ kind: End) -> some View {
        let isOn = end == kind
        let label = kind == .first ? "From" : "Up to"
        return Button {
            HapticEngine.light()
            withAnimation(AppMotion.content) {
                end = kind
                top = max(0, (kind == .first ? span.first : span.last) - 1)
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColour.grey)
                Text(summary(kind))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColour.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .fieldBox(isFocused: isOn)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(summary(kind))
        .accessibilityHint("Then choose a verse from the list")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func summary(_ kind: End) -> String {
        if kind == .last, span.last == span.count - 1 { return "The last verse" }
        let index = kind == .first ? span.first : span.last
        return "\(pack.number(index))  \(pack.verses[index].shortReference)"
    }

    private var footer: some View {
        BottomActionBar {
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 16))) {
                if !typeSize.isAccessibilitySize { useAll }
                Button { dismiss() } label: {
                    Text("Draw from \(Wording.verses(span.size))").contentTransition(.numericText())
                }
                .buttonStyle(InkButtonStyle())
                if typeSize.isAccessibilitySize { useAll }
            }
        }
    }

    private var useAll: some View {
        BarTextButton("Use all verses") {
            span = VerseSpan(count: span.count)
            dismiss()
        }
    }

    private func pick(_ index: Int) {
        HapticEngine.light()
        withAnimation(AppMotion.repeated) {
            switch end {
            case .first:
                span.start(at: index)
                end = .last
            case .last:
                span.end(at: index)
            }
        }
    }

    private var verses: some View {
        let sections = pack.sections
        let headed = sections.count > 1 ? Set(sections.map(\.lowerBound)) : []
        return VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach((0..<span.count).map { Choice(index: $0, first: span.first, last: span.last) }) { item in
                        VStack(alignment: .leading, spacing: 0) {
                            if headed.contains(item.index), !pack.verses[item.index].part.isEmpty {
                                heading(pack.verses[item.index].part, item)
                            }
                            row(item)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.bottom, 16)
            }
            .scrollPosition(id: $top, anchor: .top)
            if sections.count > 1 { chips(sections) }
        }
    }

    private func strip(_ isOn: Bool) -> some View {
        Rectangle().fill(isOn ? pack.tint.opacity(0.14) : .clear)
    }

    private func heading(_ part: String, _ item: Choice) -> some View {
        Text(part)
            .font(.footnote.weight(.medium))
            .foregroundStyle(AppColour.grey)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .padding(.leading, tile + 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .leading) { strip(item.joinsAbove).frame(width: tile) }
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ item: Choice) -> some View {
        let verse = pack.verses[item.index]
        return Button { pick(item.index) } label: {
            HStack(spacing: 16) {
                Text(pack.number(item.index))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(item.isEnd ? AppColour.onInk : item.isInside ? AppColour.ink : AppColour.grey)
                    .padding(4)
                    .frame(width: tile, height: tile)
                    .background(item.isEnd ? AppColour.ink : .clear, in: .rect(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(verse.book) \(verse.reference)")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColour.ink)
                    if !verse.title.isEmpty {
                        Text(verse.title)
                            .font(.subheadline)
                            .foregroundStyle(AppColour.grey)
                    }
                    Text(verse.verse)
                        .font(.subheadline)
                        .foregroundStyle(AppColour.grey)
                        .lineLimit(1)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 8)
            .background(alignment: .leading) {
                VStack(spacing: 0) {
                    strip(item.joinsAbove)
                    strip(item.joinsBelow)
                }
                .frame(width: tile)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(item.spoken)
        .accessibilityAddTraits(item.isEnd ? .isSelected : [])
    }

    private func chips(_ sections: [Range<Int>]) -> some View {
        VStack(spacing: 0) {
            AppColour.rule.frame(height: 1)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(sections, id: \.lowerBound) { section in
                        let isOn = section.contains(max(top ?? 0, sections[0].lowerBound))
                        ChoicePill(title: pack.verses[section.lowerBound].part, isOn: isOn) {
                            HapticEngine.light()
                            withAnimation(AppMotion.content) { top = section.lowerBound }
                        }
                    }
                }
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private extension Pack {
    func number(_ index: Int) -> String {
        VerseNumbering.code(for: verses[index])?.split(separator: " ").last.map(String.init) ?? "\(index + 1)"
    }

    private var isMixed: Bool { Set(verses.map(\.packName)).count > 1 }

    var sections: [Range<Int>] {
        guard !isMixed else { return [verses.indices] }
        let starts = verses.indices.filter { $0 == 0 || verses[$0].part != verses[$0 - 1].part }
        return zip(starts, starts.dropFirst() + [verses.count]).map { $0..<$1 }
    }

    @MainActor var titleDepth: CGFloat {
        if name == "TMS 60" { return 0.62 }
        return name.hasPrefix("TMS 180") || name == FavoritesStore.packName ? 0.46 : 0.27
    }
}
