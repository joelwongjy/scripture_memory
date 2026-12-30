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
        .fullScreenCover(item: $editing) { pack in
            VerseSpanSheet(pack: pack, span: Binding(get: { span(of: pack) }, set: { memory.remember($0, of: pack); memory.save(); deal() }))
        }
    }

    private var title: String {
        if choosing { return isAdding ? "Add a Pack" : "Choose a Pack" }
        return opened.count > 1 ? "\(opened.count) Packs" : opened.first?.shortName ?? ""
    }

    // MARK: - Stack

    private func stack(in size: CGSize) -> some View {
        let m = PouchMetrics(width: min(size.width - 2 * AppLayout.screenMargin, AppLayout.studyColumnWidth))
        return ScrollView {
            if kept.isEmpty, !lastTime.isEmpty {
                resumeRow
                    .frame(width: m.pouchWidth)
                    .padding(.top, AppLayout.screenMargin)
            }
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
        let arrivingX = layout.dockX(max(0, opened.count - 1), width: size.width)
        return ZStack {
            ForEach(Array(opened.enumerated()), id: \.element.id) { i, pack in
                docked(pack, at: CGPoint(x: layout.dockX(i, width: size.width), y: layout.dockY), m: layout.m)
                spanButton(pack, width: layout.m.pouchWidth)
                    .position(x: layout.dockX(i, width: size.width),
                              y: layout.dockY + (layout.m.halfHeight + Layout.rangeHeight) / 2)
                    .opacity(pack == arriving?.pack ? Double(spread) : 1)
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

    private func span(of pack: Pack) -> VerseSpan { memory.span(of: pack) }

    private func spanButton(_ pack: Pack, width: CGFloat) -> some View {
        let label = span(of: pack).label(pack.number)
        return Button { editing = pack } label: {
            HStack(spacing: 4) {
                Text(label).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.up.chevron.down").imageScale(.small)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.accentColor)
            .frame(width: width, height: Layout.rangeHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pack.name), \(label)")
        .accessibilityHint("Chooses which verses to draw from")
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
        .id(deck.map(\.srsKey))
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
        let verses = opened.flatMap { pack in
            let span = span(of: pack)
            return Array(pack.verses[span.first...span.last])
        }
        deck = VerseDraw.pick(verses.count, from: verses.map(\.identity)).map { verses[$0] }
        centred = deck.isEmpty ? nil : deck[deck.count / 2].srsKey
        used = []
        memory.packs = opened.map(\.name)
        memory.save()
    }

    private var lastTime: [Pack] {
        memory.packs.compactMap { name in packs.first { $0.name == name && !$0.verses.isEmpty } }
    }

    private func resume() {
        HapticEngine.soft()
        opened = lastTime
        deal()
        withAnimation(AppMotion.content) { choosing = false }
    }

    private var resumeRow: some View {
        Button(action: resume) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Same as Last Time")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    ForEach(lastTime) { pack in
                        HStack(spacing: 8) {
                            PackBadge(pack: pack)
                            Text("\(pack.shortName) · \(span(of: pack).label(pack.number))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                    }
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
    private enum Step { case first, last }

    private struct Choice: Identifiable {
        let index: Int
        let isOn: Bool
        var id: Int { index }
    }

    let pack: Pack
    @Binding var span: VerseSpan
    @State private var step = Step.first
    @State private var top: Int?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var tile = 52

    var body: some View {
        VStack(spacing: 12) {
            header
            card(.first)
            card(.last)
            footer
        }
        .padding(.horizontal, 12)
        .readableColumn()
        .presentationBackground(colorScheme == .dark ? AnyShapeStyle(Color(.systemGroupedBackground)) : AnyShapeStyle(.thickMaterial))
        .sensoryFeedback(.selection, trigger: span)
        .onAppear { top = max(0, span.first - 1) }
    }

    private var header: some View {
        ZStack(alignment: .trailing) {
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
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(Color(.secondarySystemGroupedBackground), in: Circle())
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
            }
            .accessibilityLabel("Close")
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var footer: some View {
        HStack {
            Button("Use All") {
                span = VerseSpan(count: span.count)
                dismiss()
            }
            .font(.headline)
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            Spacer()
            Button { step == .first ? go(to: .last) : dismiss() } label: {
                Text(step == .first ? "Next" : "Draw from \(Wording.verses(span.size))")
                    .font(.headline)
                    .contentTransition(.numericText())
                    .foregroundStyle(step == .first ? Color(.systemBackground) : .white)
                    .padding(.horizontal, 28)
                    .frame(minHeight: 50)
                    .background(step == .first ? Color.primary : .accentColor, in: .rect(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(CardButtonStyle())
            .accessibilityLabel(step == .first ? "Next" : "Draw from \(Wording.verses(span.size))")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private func go(to next: Step) {
        withAnimation(AppMotion.content) {
            step = next
            top = next == .first ? max(0, span.first - 1) : span.first
        }
    }

    @ViewBuilder private func card(_ kind: Step) -> some View {
        let isOpen = step == kind
        let shape = RoundedRectangle(cornerRadius: isOpen ? 32 : 20, style: .continuous)
        VStack(spacing: 0) {
            if isOpen { question(kind) } else { answer(kind) }
        }
        .frame(maxWidth: .infinity, maxHeight: isOpen ? .infinity : nil)
        .background(Color(.secondarySystemGroupedBackground), in: shape)
        .clipShape(shape)
        .shadow(color: .black.opacity(isOpen ? 0.14 : 0.06), radius: isOpen ? 20 : 8, y: isOpen ? 8 : 2)
    }

    private func answer(_ kind: Step) -> some View {
        Button { go(to: kind) } label: {
            HStack {
                Text(kind == .first ? "From" : "Up to")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 16)
                Text(summary(kind))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
            }
            .font(.subheadline)
            .padding(.horizontal, 24)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .transition(.opacity)
    }

    private func summary(_ kind: Step) -> String {
        if kind == .last, span.last == span.count - 1 { return "The last verse" }
        let index = kind == .first ? span.first : span.last
        return "\(pack.number(index)) · \(pack.verses[index].shortReference)"
    }

    private func question(_ kind: Step) -> some View {
        let lower = kind == .first ? 0 : span.first
        let sections = pack.sections.compactMap { $0.upperBound > lower ? max(lower, $0.lowerBound)..<$0.upperBound : nil }
        return VStack(alignment: .leading, spacing: 0) {
            Text(kind == .first ? "Start from?" : "Up to?")
                .font(.title.bold())
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 12)
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if kind == .last {
                        choice(tile: Image(systemName: "arrow.down.to.line"), title: "The last verse",
                               subtitle: "\(pack.number(span.count - 1)) · \(pack.verses[span.count - 1].book) \(pack.verses[span.count - 1].reference)",
                               isOn: span.last == span.count - 1) { withAnimation(AppMotion.repeated) { span.end(at: span.count - 1) } }
                            .id(-1)
                    }
                    let headed = sections.count > 1 ? Set(sections.map(\.lowerBound)) : []
                    let chosen = kind == .first ? span.first : span.last
                    ForEach((lower..<span.count).map { Choice(index: $0, isOn: $0 == chosen) }) { item in
                        let index = item.index
                        VStack(alignment: .leading, spacing: 0) {
                            if headed.contains(index), !pack.verses[index].part.isEmpty {
                                Text(pack.verses[index].part)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 12)
                                    .padding(.bottom, 4)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            verse(index, kind, isOn: item.isOn)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .scrollPosition(id: $top, anchor: .top)
            if sections.count > 1 { chips(sections) }
        }
        .transition(.opacity)
    }

    private func verse(_ index: Int, _ kind: Step, isOn: Bool) -> some View {
        let verse = pack.verses[index]
        return choice(tile: Text(pack.number(index)), title: "\(verse.book) \(verse.reference)", subtitle: verse.title,
                      isOn: isOn) {
            switch kind {
            case .first:
                span.start(at: index)
                go(to: .last)
            case .last:
                withAnimation(AppMotion.repeated) { span.end(at: index) }
            }
        }
    }

    private func choice(tile label: some View, title: String, subtitle: String, isOn: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                label
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(isOn ? Color.white : .primary)
                    .padding(4)
                    .frame(width: tile, height: tile)
                    .background(isOn ? Color.accentColor : pack.tint.opacity(0.14), in: .rect(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chips(_ sections: [Range<Int>]) -> some View {
        VStack(spacing: 0) {
            Divider()
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(sections, id: \.lowerBound) { section in
                        let isOn = section.contains(max(top ?? 0, sections[0].lowerBound))
                        Button { withAnimation(AppMotion.content) { top = section.lowerBound } } label: {
                            Text(pack.verses[section.lowerBound].part)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .overlay { Capsule().strokeBorder(isOn ? Color.primary : Color(.separator), lineWidth: isOn ? 1.5 : 1) }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 24)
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
