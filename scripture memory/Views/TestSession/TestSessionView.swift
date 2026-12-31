import SwiftUI

/// A Quiz (free navigation, scored in Entire Verse mode) or a daily SRS review
/// (forward-only; each card is rated to schedule it).
struct TestSessionView: View {

    // MARK: - State

    @StateObject private var vm:     TestSessionViewModel
    @StateObject private var speech: SpeechRecognizer = SpeechRecognizer()
    @ObservedObject private var learning = LearningStore.shared

    @AppStorage(StudyMode.storageKey) private var studyMode: StudyMode = .standard
    @AppStorage(WordHints.storageKey) private var wordHints = WordHints.saved()
    @AppStorage(WordHints.noticeKey) private var fadeNoticeSeen = false
    @State private var fadeNoticeVerse: Int?
    @ScaledMetric(relativeTo: .footnote) private var fadeNoticeRoom: CGFloat = 60

    @FocusState private var isInputFocused: Bool
    @FocusState private var submitFocus:    SubmitField?

    @State private var drag                  = CardDrag()
    @State private var isCardFlying          = false
    @State private var flyDirection: Int     = 0
    @State private var flight                = 0
    @State private var speechTarget: SubmitField = .title
    @State private var isScrubbing           = false
    @State private var isPeeking             = false
    @State private var isShortWindow         = false
    /// Pending "marked complete" undo prompt.
    @State private var undoToastState:       UndoToastState?
    @State private var activeTime            = ActiveTimer()
    @State private var undoCount             = 0
    @State private var usedVoice             = false
    @State private var loggedStart           = false
    @State private var loggedEnd             = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.scenePhase) private var scenePhase

    let onSessionEnded: (() -> Void)?
    /// A review's last card was rated: called with this round's ratings and the
    /// cards that went back into learning, in place of closing the screen.
    let onRoundEnded:   ((_ grades: [SRSGrade], _ missed: [Verse]) -> Void)?
    /// The session moved on to this card.
    let onCardShown:    ((Verse) -> Void)?
    let sessionKind:    SessionKind
    let round:          Int
    let entry:          PracticeEntry?
    let book:           String?
    let isLearntReview: Bool

    // MARK: - Init

    init(session: TestSession, onSessionEnded: (() -> Void)? = nil,
         onRoundEnded: ((_ grades: [SRSGrade], _ missed: [Verse]) -> Void)? = nil,
         onCardShown: ((Verse) -> Void)? = nil) {
        _vm = StateObject(wrappedValue: TestSessionViewModel(verses: session.verses, kind: session.kind,
                                                               startIndex: session.startIndex))
        self.onSessionEnded = onSessionEnded
        self.onRoundEnded   = onRoundEnded
        self.onCardShown    = onCardShown
        self.sessionKind    = session.kind
        self.round          = session.round
        self.entry          = session.entry
        self.book           = session.book
        self.isLearntReview = session.isLearntReview
    }

    private var isReview: Bool { sessionKind == .srs }

    /// The daily review reads "Review", and "Review again" once it comes back
    /// round to the cards you missed; a self-test picked on the Quiz tab, "Quiz".
    private var sessionTitle: String {
        switch sessionKind {
        case .srs:    return round > 1 ? "Review again" : "Review"
        case .pack:   return book ?? "Practice"
        case .custom: return "Quiz"
        }
    }

    /// A quiz is drawn from packs the user picked, so naming the pack on the card
    /// would give half the answer away. The review deck mixes everything, so there
    /// the label is orientation, not a clue.
    private var showsCardLabel: Bool { isReview }

    private var positionLabel: String { "Verse \(vm.currentIndex + 1) of \(vm.verses.count)" }

    private var firstSubmitField: SubmitField {
        vm.currentVerse?.titleWords.isEmpty == true ? .verse : .title
    }

    private var fadeNotice: String? {
        guard studyMode.usesWordBlanks, wordHints == .fading, !vm.isCardComplete, !showSessionSummary,
              let verse = vm.currentVerse, !fadeNoticeSeen || fadeNoticeVerse == verse.id else { return nil }
        return WordHints.notice(faded: wordHints.faded(SRSStore.shared.state(for: verse)))
    }

    private var isEditing: Bool { isInputFocused || submitFocus != nil }

    private var movesWithArrows: Bool { !isReview && studyMode != .submit && !showSessionSummary }

    private var isLastCard: Bool { vm.currentIndex >= vm.verses.count - 1 }

    private func pan(cardWidth: CGFloat, cardHeight: CGFloat, room: CGFloat) -> CGFloat {
        guard let verse = vm.currentVerse else { return 0 }
        guard !vm.isCardComplete else { return room - cardHeight }
        let inner = CGSize(width: cardWidth - 2 * AppLayout.cardPadding, height: cardHeight - 2 * AppLayout.cardPadding)
        let line: ClosedRange<CGFloat>
        if studyMode == .submit {
            guard vm.submitResults[verse.id] == nil else { return 0 }
            line = SubmitCardLayout(verse: verse, size: inner, growth: dynamicType.studyGrowth)
                .line(in: submitFocus ?? .title, typed: vm.verseInput)
        } else {
            line = StudyCardLayout(verse: verse, size: inner, growth: dynamicType.studyGrowth, hasLabel: showsCardLabel)
                .line(in: vm.activeSection, revealed: vm.revealedCount(for: verse.id, section: vm.activeSection))
        }
        return -StudyWindow.pan(lineTop: line.lowerBound, lineBottom: line.upperBound, cardHeight: cardHeight, room: room)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            session
                .toolbar { toolbar }
                .pageBar()
        }
    }

    private var session: some View {
        GeometryReader { geo in
            // Full width on a phone; a centred column on a wide window.
            let columnWidth = min(geo.size.width, AppLayout.studyColumnWidth)
            let cardWidth   = columnWidth - 2 * AppLayout.screenMargin
            let cardHeight = cardWidth / AppLayout.cardAspect
            let isShort     = geo.size.height < AppLayout.shortStudyHeight

            // Reserve the same card footprint when the keyboard gives way to the result.
            let compactResult = geo.size.height < cardHeight + 280
            VStack(spacing: 0) {
                GeometryReader { area in
                    let room  = max(72, area.size.height - 12)
                    let growth = dynamicType.studyGrowth
                    let isCut = isShort && room < cardHeight
                    let pans  = studyMode != .flashcards && (isCut || !vm.isCardAnswered)
                        && StudyWindow.pans(normal: cardHeight, growth: growth, room: room, isShort: isShort)
                    let fitH  = StudyWindow.grownHeight(normal: cardHeight, growth: growth, room: room)
                    let cardH = pans ? StudyWindow.pannedHeight(normal: cardHeight, growth: growth) : fitH
                    let peekH = pans && isCut ? cardH : fitH
                    let offset = pans ? pan(cardWidth: cardWidth, cardHeight: cardH, room: room) : 0
                    ZStack {
                        cardStack(pans: pans)
                            .frame(width: cardWidth, height: cardH)
                            .offset(y: offset)
                        if isPeeking, let verse = vm.currentVerse {
                            AnswerCard(verse: verse, revealed: true)
                                .frame(width: cardWidth, height: peekH)
                                .offset(y: isCut ? offset : 0)
                                .frame(height: cardH, alignment: .top)
                                .allowsHitTesting(false)
                                .transition(.opacity)
                                .zIndex(100)
                        }
                    }
                    .animation(AppMotion.control, value: offset)
                    .frame(width: cardWidth, height: pans ? room : nil, alignment: .top)
                    .modifier(ClipWhen(active: pans))
                    .overlay(alignment: .topTrailing) {
                        if isShortWindow { shortWindowPosition }
                    }
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .overlay(alignment: .top) {
                        if area.size.height - cardH > 44 + fadeNoticeRoom, let fadeNotice {
                            Text(fadeNotice)
                                .font(.footnote)
                                .foregroundStyle(AppColour.grey)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(width: cardWidth)
                                .offset(y: cardH + 44)
                                .transition(.opacity)
                                .onAppear {
                                    fadeNoticeVerse = vm.currentVerse?.id
                                    fadeNoticeSeen = true
                                }
                        }
                    }
                }
                .frame(height: compactResult ? nil : showSessionSummary ? cardHeight + 12 : macCardRoom(cardHeight))

                // Review is forward-only (you advance by rating; Undo goes back),
                // so only Quiz gets the scrubber.
                if vm.verses.count > 1, !isReview, !isShort {
                    scrubberRow
                        .padding(.horizontal, AppLayout.screenMargin)
                        .padding(.bottom, 6)
                }

                bottomControls(isShort: isShort, compactResult: compactResult)
            }
            .frame(width: columnWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Desktop.isMac ? .top : .center)
        }
        .keyCommand(.leftArrow, isEnabled: movesWithArrows && vm.currentIndex > 0) {
            moveProgrammatically { vm.goBackward() }
        }
        .keyCommand(.rightArrow, isEnabled: movesWithArrows && !isLastCard) {
            moveProgrammatically { vm.goForward() }
        }
        .keyCommand(.space, isEnabled: studyMode == .flashcards && !showSessionSummary) { vm.toggleAnswer() }
        .background(AppColour.page)
        .onGeometryChange(for: Bool.self) {
            StudyWindow.dropsTitle(height: $0.size.height, topInset: $0.safeAreaInsets.top)
        } action: { isShortWindow = $0 }
        .undoToast($undoToastState)
        .speechErrorAlert(speech)
        .onAppear(perform: logStart)
        .onDisappear {
            if speech.isListening { speech.stopListening() }
            vm.flushProgress()
            logEnd(finished: showSessionSummary)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                activeTime.resume()
            } else {
                activeTime.pause()
                vm.flushProgress()
            }
            if phase == .background, speech.isListening { speech.stopListening() }
        }
        .onChange(of: vm.currentIndex) { _, _ in
            if let verse = vm.currentVerse { onCardShown?(verse) }
            fadeNoticeVerse = nil
            isPeeking = false
            vm.clearInputs()
            vm.resetDictation()
            if speech.isListening { speech.stopListening() }
            if isScrubbing {
                // A programmatic move keeps the keyboard as it was; just point
                // Entire Verse's focus at the new card's title.
                if submitFocus != nil { submitFocus = firstSubmitField }
            } else {
                refocusIfNeeded()
            }
        }
        .onChange(of: speech.transcript) { _, text in
            guard speech.isListening else { return }
            vm.applyDictation(text, to: speechTarget)
        }
        .onChange(of: vm.isCardAnswered) { _, answered in
            if answered { isPeeking = false }
        }
        .onChange(of: isPeeking) { _, peeking in
            if peeking, let verse = vm.currentVerse { vm.notePeek(at: verse) }
        }
        .onChange(of: submitFocus) { _, newFocus in
            guard speech.isListening, let newFocus else { return }
            speech.stopListening()
            speechTarget = newFocus
            vm.resetDictation()
            speech.startListening()
        }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            focusInput()
        }
    }

    private func speakAnswer() {
        guard let verse = vm.currentVerse else { return }
        AccessibilityNotification.Announcement("\(verse.spokenHeading). \(verse.verse)").post()
    }

    private func macCardRoom(_ cardHeight: CGFloat) -> CGFloat? {
        guard Desktop.isMac else { return nil }
        return cardHeight + (fadeNotice == nil ? 32 : 60 + fadeNoticeRoom)
    }

    private var shortWindowPosition: some View {
        Text(positionLabel)
            .font(.caption)
            .foregroundStyle(AppColour.grey)
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.regularMaterial, in: Capsule())
            .padding(8)
            .accessibilityLabel("\(sessionTitle), \(positionLabel)")
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        CloseBarItem {
            if speech.isListening { speech.stopListening() }
            if showSessionSummary { finishSession() } else { dismiss() }
        }
        if isReview {
            // On the leading edge so it stays reachable while the keyboard is up.
            BarItem(.leading) {
                BarIconButton("Undo last rating", "arrow.uturn.backward", action: undoLastGrade)
                    .keyboardShortcut("z")
                    .disabled(vm.gradedOrder.isEmpty)
            }
        }
        if !isShortWindow {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(sessionTitle)
                        .font(.headline)
                    if vm.verses.count > 1 {
                        Text(positionLabel)
                            .font(.caption)
                            .foregroundStyle(AppColour.grey)
                            .monospacedDigit()
                    }
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
        if isEditing, !Desktop.isMac {
            BarItem(.trailing) {
                BarIconButton("Hide keyboard", "keyboard.chevron.compact.down") {
                    isInputFocused = false
                    submitFocus = nil
                }
            }
        }
    }

    // MARK: - Card Stack

    private func cardStack(pans: Bool) -> some View {
        ZStack {
            if vm.currentIndex + 2 < vm.verses.count {
                backgroundCard(at: vm.currentIndex + 2)
                    .scaleEffect(0.90).offset(y: 24).zIndex(0)
            }
            if vm.currentIndex + 1 < vm.verses.count {
                backgroundCard(at: vm.currentIndex + 1)
                    .modifier(CardDragPlacement(drag: drag, role: .next))
                    .zIndex(1)
            }
            if let verse = vm.currentVerse {
                let frontCard = makeCard(verse: verse, verseIndex: vm.currentIndex, interactive: true)
                    .activityBadge(for: showSessionSummary || isShortWindow || pans ? nil : verse, isSpokenAlone: true)
                    .modifier(CardDragPlacement(drag: drag, role: .front))
                    .accessibilityHidden(isPeeking)
                    .zIndex(2)
                // In Review a rating advances the queue and Undo goes back.
                let swipingCard = frontCard.simultaneousGesture(swipeGesture, including: isReview ? .subviews : .all)
                if studyMode == .submit {
                    // The card is two text inputs here; a card-wide tap would
                    // steal focus from the verse editor.
                    swipingCard
                } else if studyMode == .flashcards {
                    swipingCard
                        .onTapGesture { vm.toggleAnswer() }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { vm.toggleAnswer() }
                } else {
                    swipingCard
                        // Tap anywhere on the card to bring the keyboard back.
                        .simultaneousGesture(
                            TapGesture().onEnded {
                                guard !vm.isCardComplete else { return }
                                focusInput()
                            }
                        )
                }
            }
            if vm.currentIndex > 0 {
                WhileDraggingBack(drag: drag) {
                    makeCard(verse: vm.verses[vm.currentIndex - 1], verseIndex: vm.currentIndex - 1, interactive: false)
                        .modifier(CardDragPlacement(drag: drag, role: .previous))
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .zIndex(3)
            }
        }
    }

    @ViewBuilder
    private func backgroundCard(at index: Int) -> some View {
        if vm.verses.indices.contains(index) {
            makeCard(verse: vm.verses[index], verseIndex: index, interactive: false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func makeCard(verse: Verse, verseIndex: Int, interactive: Bool) -> some View {
        let hasResult = vm.submitResults[verse.id] != nil
        let isBehind = verseIndex < vm.currentIndex
        let isAhead = verseIndex > vm.currentIndex
        let isDirectNext = verseIndex == vm.currentIndex + 1
        let isDirectPrev = verseIndex == vm.currentIndex - 1

        // Entire Verse: the front card, and an unanswered neighbour about to swipe
        // in, show the input surface so it doesn't flash masked text on arrival.
        let showSubmitSurface = studyMode == .submit
            && (interactive || (isDirectNext && !hasResult) || (isDirectPrev && !hasResult))

        if studyMode == .flashcards {
            AnswerCard(verse: verse, revealed: vm.answerIsVisible(verse.id))
        } else if interactive, studyMode != .submit, vm.isCardComplete {
            AnswerCard(verse: verse, revealed: true)
        } else if showSubmitSurface {
            SubmitCardView(
                verse: verse,
                cardLabel: vm.cardLabel(for: verse),
                titleText: interactive ? $vm.titleInput : .constant(""),
                verseText: interactive ? $vm.verseInput : .constant(""),
                result: interactive ? vm.submitResults[verse.id] : nil,
                focusedField: $submitFocus,
                isCurrentLearning: learning.isCurrent(verse),
                showCardLabel: showsCardLabel,
                onReturn: { if vm.hasSubmitInput { submitAnswer() } }
            )
            .allowsHitTesting(interactive)
        } else {
            // Entire Verse: cards behind the front one stay fully masked.
            let forceMasked = studyMode == .submit && !interactive
                && ((isAhead && (!isDirectNext || hasResult)) || isBehind)
            let titleRev = forceMasked ? 0 : vm.revealedCount(for: verse.id, section: .title)
            let verseRev = forceMasked ? 0 : vm.revealedCount(for: verse.id, section: .verse)
            FlashcardView(
                verse: verse,
                cardLabel: vm.cardLabel(for: verse),
                titleRevealedCount: titleRev,
                verseRevealedCount: verseRev,
                activeSection: vm.activeSection,
                faded: wordHints.faded(SRSStore.shared.state(for: verse)),
                onSectionTap: interactive ? { section in
                    vm.activeSection = section
                    DispatchQueue.main.async { focusInput() }
                } : nil,
                showCardLabel: showsCardLabel,
                isCurrentLearning: learning.isCurrent(verse)
            )
            .equatable()
        }
    }

    // MARK: - Scrubber

    private var scrubberRow: some View {
        VerseScrubberRow(
            verseCount: vm.verses.count,
            currentIndex: $vm.currentIndex,
            isScrubbing: $isScrubbing,
            onScrubIndexChange: { vm.saveProgress() },
            onStepBack: {
                HapticEngine.light()
                moveProgrammatically(refocus: false) { vm.goBackward() }
            },
            onStepForward: {
                HapticEngine.light()
                moveProgrammatically(refocus: false) { vm.goForward() }
            }
        )
    }

    // MARK: - Bottom Controls

    /// A review isn't over until every card is rated, not merely revealed;
    /// otherwise the last card would never get its rating buttons.
    private var showSessionSummary: Bool {
        isReview ? vm.allCardsGraded : vm.isSessionComplete
    }

    private func bottomControls(isShort: Bool, compactResult: Bool) -> some View {
        VStack(spacing: 12) {
            if showSessionSummary {
                SessionCompletePanel(vm: vm, studyMode: studyMode, isReview: isLearntReview, compact: compactResult,
                                     onRetry: retrySession, onDone: finishSession)
            } else {
                cardControlBand
            }

            // Quiz has no rating to advance the learning cursor, so finishing the
            // current learning verse offers a manual "Mark learnt".
            if !showSessionSummary, !isReview, vm.isCardComplete,
               let v = vm.currentVerse, learning.isCurrent(v) {
                MarkCompleteButton {
                    learning.markLearnt(v)
                    HapticEngine.success()
                    undoToastState = .markedComplete(v, learning: learning)
                }
                .accessibilityLabel("Mark as learnt")
                .transition(.scale.combined(with: .opacity))
            }

            // A submission with errors can finish without a perfect score.
            if studyMode == .submit, !isReview, !showSessionSummary, vm.isCardAnswered,
               vm.verses.allSatisfy({ vm.submitResults[$0.id] != nil }) {
                Button(action: finishSession) {
                    Text("Finish")
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.bottom, isShort ? 6 : 24)
        .padding(.top, 6)
        .animation(AppMotion.content, value: vm.isCardComplete)
        .animation(AppMotion.content, value: vm.isCardAnswered)
        .animation(AppMotion.content, value: vm.isSessionComplete)
    }

    /// The current card's controls. Hold-to-peek sits on the leading edge until
    /// the card is answered.
    private var cardControlBand: some View {
        HStack(alignment: .center, spacing: StudyControlMetrics.rowSpacing) {
            if studyMode != .flashcards, !vm.isCardAnswered {
                PeekHoldButton(isPeeking: $isPeeking, onAccessiblePeek: speakAnswer)
                    .transition(.opacity)
            }
            Group {
                if isReview, studyMode == .flashcards || vm.isCardComplete, let verse = vm.currentVerse {
                    gradingButtons(for: verse)
                } else if vm.isCardComplete {
                    nextButton
                } else if studyMode == .flashcards {
                    // Keep the scrubber stationary until the first reveal enables Next.
                    nextButton.hidden()
                } else if studyMode == .submit {
                    submitControls
                } else {
                    RecallInputField(vm: vm, studyMode: studyMode,
                                     isListening: speech.isListening,
                                     isFocused: $isInputFocused,
                                     onToggleSpeech: toggleSpeech)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func gradingButtons(for verse: Verse) -> some View {
        SRSGradingButtons(
            state:     vm.displayState(for: verse),
            suggested: vm.suggestedGradeFor(verse),
            selected:  vm.sessionGrades[verse.id],
            now:       Date(),
            onPick:    { grade in
                guard vm.currentVerse?.id == verse.id else { return }
                gradeAndAdvance(grade)
            }
        )
    }

    private var nextButton: some View {
        Button {
            HapticEngine.light()
            moveProgrammatically { vm.goForward() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                Text("Next")
            }
        }
        .buttonStyle(InkButtonStyle())
        .keyboardShortcut(.defaultAction)
        .disabled(isLastCard)
    }

    /// Entire Verse mode: mic + Submit before scoring; after, rating buttons in a
    /// review, or Try Again + Next in a quiz.
    @ViewBuilder
    private var submitControls: some View {
        let hasResult = vm.currentVerse.flatMap { vm.submitResults[$0.id] } != nil
        if hasResult {
            if isReview, let verse = vm.currentVerse {
                gradingButtons(for: verse)
            } else {
                HStack(spacing: 10) {
                    TryAgainButton { vm.retrySubmit() }
                    Button {
                        HapticEngine.light()
                        moveProgrammatically { vm.goForward() }
                    } label: {
                        Text("Next")
                    }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(isLastCard)
                            }
            }
        } else {
            SubmitAnswerRow(
                isListening: speech.isListening,
                canSubmit: vm.hasSubmitInput,
                onToggleSpeech: toggleSpeech,
                onHint: { vm.fillNextHintWord(startingWithVerse: submitFocus == .verse) },
                onSubmit: submitAnswer
            )
        }
    }

    private func submitAnswer() {
        if speech.isListening { speech.stopListening() }
        let result = vm.handleSubmit()
        submitFocus = nil
        result?.isAllCorrect == true ? HapticEngine.success() : HapticEngine.error()
    }

    // MARK: - Swipe Gesture

    private var swipeGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                // Skip predominantly-vertical drags so TextEditor scroll/selection in submit mode survives.
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                if isCardFlying { commitSwipe() }
                let canNext = vm.currentIndex < vm.verses.count - 1
                let canPrev = vm.currentIndex > 0
                drag.offset = CardSwipeConfig.clampedDragTranslation(
                    value.translation,
                    canGoNext: canNext,
                    canGoPrev: canPrev
                )
            }
            .onEnded { value in
                if isCardFlying { commitSwipe() }
                let isHorizontal = abs(value.translation.width) > abs(value.translation.height)
                let vx = value.predictedEndTranslation.width
                if isHorizontal,
                   (drag.offset.width < -CardSwipeConfig.threshold || vx < -CardSwipeConfig.velocityThreshold),
                   vm.currentIndex < vm.verses.count - 1 {
                    swipeForward(speed: -value.velocity.width)
                } else if isHorizontal,
                          (drag.offset.width > CardSwipeConfig.threshold || vx > CardSwipeConfig.velocityThreshold),
                          vm.currentIndex > 0 {
                    swipeBackward(speed: value.velocity.width)
                } else {
                    withAnimation(AppMotion.control) { drag.offset = .zero }
                    // Drag started (dismissing keyboard) but wasn't committed — restore focus.
                    DispatchQueue.main.asyncAfter(deadline: .now() + AppMotion.settleShort) { refocusIfNeeded() }
                }
            }
    }

    private func swipeForward(speed: CGFloat) {
        isScrubbing = true
        isCardFlying = true
        flyDirection = -1
        HapticEngine.light()
        fly(to: CGSize(width: -CardSwipeConfig.flyWidth, height: drag.offset.height), speed: speed)
    }

    private func swipeBackward(speed: CGFloat) {
        isScrubbing = true
        isCardFlying = true
        flyDirection = 1
        HapticEngine.light()
        fly(to: CGSize(width: CardSwipeConfig.prevCardOffset, height: 0), speed: speed)
    }

    private func fly(to target: CGSize, speed: CGFloat) {
        let duration = CardSwipeConfig.flyDuration(distance: abs(target.width - drag.offset.width), speed: speed)
        flight += 1
        let current = flight
        withAnimation(.easeOut(duration: duration)) { drag.offset = target }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            if current == flight { commitSwipe() }
        }
    }

    private func commitSwipe() {
        guard isCardFlying else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if flyDirection < 0 {
                vm.goForward()
            } else if flyDirection > 0 {
                vm.goBackward()
            }
            drag.offset = .zero
            isCardFlying = false
            flyDirection = 0
        }
        // Refocus immediately so the keyboard comes back before its dismiss animation finishes.
        if !vm.isCardComplete && !vm.isSessionComplete { focusInput() }
        DispatchQueue.main.asyncAfter(deadline: .now() + AppMotion.settle) { isScrubbing = false }
    }

    // MARK: - Focus & Speech

    /// Runs a move the user didn't make by dragging (a button, a jump, a rating).
    /// `isScrubbing` marks it as programmatic until the animation settles; then
    /// the keyboard comes back if there's a card to type.
    private func moveProgrammatically(refocus: Bool = true, _ move: () -> Void) {
        isScrubbing = true
        move()
        DispatchQueue.main.asyncAfter(deadline: .now() + AppMotion.settle) {
            isScrubbing = false
            if refocus { refocusIfNeeded() }
        }
    }

    private func retrySession() {
        let staysOnFirstCard = vm.currentIndex == 0
        vm.resetAllProgress()
        if staysOnFirstCard { refocusIfNeeded() }
    }

    private func refocusIfNeeded() {
        guard studyMode != .flashcards, !vm.isCardComplete else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { focusInput() }
    }

    /// Puts the keyboard back on the answer input, retrying until it takes.
    /// Finishing a card unmounts the input, and focusing a field that's still
    /// animating in gets dropped; retrying costs nothing when the first attempt lands.
    private func focusInput(retriesLeft: Int = 4) {
        guard studyMode != .flashcards, !vm.isCardComplete else { return }
        studyMode == .submit ? (submitFocus = firstSubmitField) : (isInputFocused = true)
        guard retriesLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            guard !vm.isCardComplete else { return }
            let landed = studyMode == .submit ? (submitFocus != nil) : isInputFocused
            if !landed { focusInput(retriesLeft: retriesLeft - 1) }
        }
    }

    private func toggleSpeech() {
        if speech.isListening {
            speech.stopListening()
        } else {
            speechTarget = submitFocus ?? firstSubmitField
            // The recognizer restarts its transcript from empty, so the matched
            // word count starts over with it.
            vm.resetDictation()
            speech.startListening()
            usedVoice = true
        }
    }

    // MARK: - Session Flow

    /// Clears saved progress and closes the session.
    private func finishSession() {
        logEnd(finished: true)
        vm.finishProgress()
        onSessionEnded?()
        dismiss()
    }

    /// Rates the current card, then moves on (or ends the round after the last card).
    private func gradeAndAdvance(_ grade: SRSGrade) {
        vm.grade(grade)
        if isLastCard {
            if let onRoundEnded {
                logEnd(finished: true)
                vm.finishProgress()
                onRoundEnded(vm.verses.compactMap { vm.sessionGrades[$0.id] }, missedCards())
            } else {
                finishSession()
            }
        } else {
            moveProgrammatically { vm.goForward() }
        }
    }

    /// Cards this round put back into learning and due again within the
    /// learn-ahead window.
    private func missedCards() -> [Verse] {
        let soon = Date().addingTimeInterval(SRSQueueBuilder.learnAhead)
        return vm.verses.filter { verse in
            guard let state = SRSStore.shared.state(for: verse) else { return false }
            return state.phase == .learning && state.due <= soon
        }
    }

    // MARK: - Analytics

    private var analyticsKind: StudySessionKind {
        switch sessionKind {
        case .srs:    return round > 1 ? .extraRound : .review
        case .custom: return .quiz
        case .pack:   return .practice
        }
    }

    private func logStart() {
        guard !loggedStart, Analytics.isEnabled else { return }
        loggedStart = true
        activeTime = ActiveTimer()
        Analytics.log(.screenViewed(isReview ? .dailyReview : sessionKind == .pack ? .practice : .quizSession))
        var start = StudySessionStart(kind: analyticsKind, cards: vm.verses.count,
                                      studyMode: studyMode.rawValue,
                                      wordHints: studyMode.usesWordBlanks ? wordHints.rawValue : nil)
        if isReview {
            start.reviewedToday = SRSStore.shared.reviewedToday()
            for verse in vm.verses {
                switch SRSStore.shared.state(for: verse)?.phase {
                case nil where learning.isLearnt(verse): start.knownCards += 1
                case nil:       start.newCards += 1
                case .learning: start.learningCards += 1
                case .review:   start.dueCards += 1
                }
            }
        }
        if sessionKind == .pack {
            start.pack = book == nil ? vm.verses.first?.packName : nil
            start.entry = entry
        }
        Analytics.log(.sessionStarted(start))
    }

    private func logEnd(finished: Bool) {
        guard loggedStart, !loggedEnd, Analytics.isEnabled else { return }
        loggedEnd = true
        let grades = vm.verses.compactMap { vm.sessionGrades[$0.id] }
        var summary = StudySessionSummary(kind: analyticsKind, finished: finished,
                                          cards: vm.verses.count,
                                          cardsDone: isReview ? grades.count : vm.completedCount,
                                          seconds: activeTime.elapsed())
        summary.again = grades.filter { $0 == .again }.count
        summary.hard  = grades.filter { $0 == .hard }.count
        summary.good  = grades.filter { $0 == .good }.count
        summary.easy  = grades.filter { $0 == .easy }.count
        summary.peeks = vm.peekedVerseIds.count
        summary.undos = undoCount
        summary.usedVoice = usedVoice
        if studyMode == .submit {
            summary.mistakes = -vm.sessionScore
        } else if studyMode.usesWordBlanks {
            summary.misses = vm.misses
        }
        Analytics.log(.sessionEnded(summary))
    }

    /// Undo the last rating and go back to that card to rate it again.
    private func undoLastGrade() {
        guard let index = vm.undoLastGrade() else { return }
        undoCount += 1
        HapticEngine.light()
        moveProgrammatically(refocus: false) { vm.currentIndex = index }
    }
}

/// Only clips the card stack when short-window panning needs it, avoiding an
/// offscreen GPU mask pass on normal portrait typing frames.
private struct ClipWhen: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content.clipShape(Rectangle().inset(by: active ? 0 : -1000))
    }
}
