import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage(StudyMode.storageKey)          private var studyMode:    StudyMode    = .standard
    @AppStorage(BibleVersion.storageKey)       private var bibleVersion: BibleVersion = .niv84
    @AppStorage(WordHints.storageKey) private var wordHints = WordHints.saved()
    @AppStorage(NewCardCap.amountKey) private var newCapAmount:  Int        = NewCardCap.fallback.amount
    @AppStorage(NewCardCap.unitKey)   private var newCapUnit:    NewCapUnit = NewCardCap.fallback.unit
    @AppStorage(NewCardCap.dailyReviewCapKey) private var dailyReviewCap: Int = NewCardCap.dailyReviewCapDefault
    @AppStorage(SRSQueueBuilder.NewCardPolicy.reviewsKnownKey)
    private var reviewsKnownVerses = SRSQueueBuilder.NewCardPolicy.reviewsKnownDefault
    @AppStorage(CardAppearance.storageKey)     private var cardAppearance: CardAppearance = .alwaysLight

    @AppStorage(NotificationManager.Keys.enabled) private var reminderEnabled = false
    @AppStorage(NotificationManager.Keys.hour)    private var reminderHour    = NotificationManager.defaultHour
    @AppStorage(NotificationManager.Keys.minute)  private var reminderMinute  = NotificationManager.defaultMinute

    @AppStorage(Analytics.shareUsageKey) private var shareUsage = Analytics.shareUsageDefault

    @State private var showResetSRSAlert      = false
    @State private var exportedFile: ExportedFile?
    @State private var exporting = false
    @State private var exportFailed = false
    @State private var nothingToExport        = false
    @State private var showNotifDeniedAlert   = false
    @State private var showLearningSetup      = false
    @State private var settlingLogs: [String: Task<Void, Never>] = [:]

    @ObservedObject private var learning  = LearningStore.shared
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @ObservedObject private var appIcon   = AppIconManager.shared

    @Environment(\.openURL) private var openURL

    private var learningOrdered: [Verse] { Catalogue.verses(in: packPrefs.visible(from: bibleVersion.packs)) }

    /// Book + reference of the verse the user is currently on, for the Settings row.
    private var currentLearningLabel: String {
        let ordered = learningOrdered
        guard !ordered.isEmpty else { return "None" }
        guard let cur = learning.current(in: ordered) else { return "All learnt" }
        return "\(cur.verse.book) \(cur.verse.reference)"
    }

    private var studyModeSelection: Binding<StudyMode> {
        Binding(get: { studyMode }, set: { mode in
            guard mode != studyMode else { return }
            studyMode = mode
            HapticEngine.light()
            if mode == .flashcards { UserDefaults.standard.set(true, forKey: StudyMode.flashcardsNoticeKey) }
            logSetting("studyMode", mode.rawValue)
        })
    }

    // Built in steps so the compiler can type-check it in reasonable time.
    var body: some View {
        loggedList
            // Hosted on the List (not the Learning Section) so the first presentation
            // doesn't self-dismiss — a sheet anchored to a lazy List section can tear
            // down on its initial layout pass.
            .sheet(isPresented: $showLearningSetup) {
                LearningSetupView().roomySheetOnMac().closeHaptic()
            }
            .sheet(item: $exportedFile) { file in
                ActivityView(items: [file.url])
                    .presentationDetents([.medium, .large])
            }
            .alert("Couldn’t export deck", isPresented: $exportFailed) {
                Button("Try again", action: exportToAnki)
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Check that you have enough free space and try again.")
            }
            .alert("Nothing to export yet", isPresented: $nothingToExport) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Start a pack or make your own, and it will be included.")
            }
    }

    private var loggedList: some View {
        list
            .onNewValue(of: wordHints)          { logSetting("wordHints", $0.rawValue) }
            .onNewValue(of: newCapAmount)       { logSettingOnceSettled("newCards", "\($0)") }
            .onNewValue(of: newCapUnit)         { logSetting("newCardsPer", $0.rawValue) }
            .onNewValue(of: dailyReviewCap)     { logSettingOnceSettled("reviewsPerDay", "\($0)") }
            .onNewValue(of: reviewsKnownVerses) { logSetting("reviewEarlierVerses", "\($0)") }
            .onNewValue(of: cardAppearance)     { logSetting("cardAppearance", $0.rawValue) }
            .onNewValue(of: reminderEnabled)    { logSetting("dailyReminder", "\($0)") }
    }

    private var list: some View {
        AppList {
            Group {
                studySection
                if studyMode.usesWordBlanks { wordHintsSection }
                learningSection
                dailyReviewSection
                remindersSection
                displaySection
                privacySection
                dataSection
                aboutSection
            }
        }
        .tabTitle("Settings")
        .analyticsScreen(.settings)
    }

    // MARK: - Sections

    private var studySection: some View {
        AppSection(title: "Study") {
            ForEach(StudyMode.allCases, id: \.self) { mode in
                choice(mode.displayName, mode.instructions, isOn: mode == studyMode) {
                    studyModeSelection.wrappedValue = mode
                }
            }
        }
    }

    private var wordHintsSection: some View {
        AppSection(title: "Word blanks") {
            ForEach(WordHints.allCases, id: \.self) { hints in
                choice(hints.displayName, hints.explanation, isOn: hints == wordHints) { wordHints = hints }
            }
        }
    }

    private func choice(_ title: String, _ detail: String, isOn: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 12) {
                explained(title, detail)
                Spacer(minLength: 0)
                Radio(isOn: isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func explained(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.footnote).foregroundStyle(AppColour.grey).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var learningSection: some View {
        TitledSection("Learning") {
            Button {
                showLearningSetup = true
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Current verse").fontWeight(.medium)
                        Text(currentLearningLabel).font(.subheadline).foregroundStyle(AppColour.grey)
                    }
                    Spacer(minLength: 8)
                    Text("Change").textAction(.body)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var dailyReviewSection: some View {
        TitledSection("Daily review") {
            capRow(icon: "sparkles", title: newCapUnit.settingTitle,
                   binding: $newCapAmount, range: 0...50)
            // The period the cap above is counted over. Two a week is the
            // pace the printed programmes set; a per-day cap of 1 quietly
            // permits seven a week, which is how the queue becomes a backlog.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    rowLabel("Limit new verses by", "calendar")
                    Spacer(minLength: 0)
                    capUnitPicker.fixedSize()
                }
                VStack(alignment: .leading, spacing: 8) {
                    rowLabel("Limit new verses by", "calendar")
                    capUnitPicker
                }
            }
            capRow(icon: "arrow.clockwise", title: "Reviews per day",
                   binding: $dailyReviewCap, range: 0...500)
            Toggle(isOn: $reviewsKnownVerses) {
                rowLabel("Review learnt verses", "checkmark.circle")
            }
        }
    }

    private var capUnitPicker: some View {
        Picker("Limit new verses by", selection: $newCapUnit) {
            ForEach(NewCapUnit.allCases, id: \.self) { unit in
                Text(unit.pickerLabel).tag(unit)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var remindersSection: some View {
        TitledSection("Reminders") {
            Toggle(isOn: $reminderEnabled) {
                rowLabel("Daily reminder", "bell.badge")
            }
            if reminderEnabled {
                DatePicker("Time",
                           selection: reminderTime,
                           displayedComponents: .hourAndMinute)
            }
        }
        .onChange(of: reminderEnabled) { _, on in handleReminderToggle(on) }
        .onChange(of: reminderHour)    { _, _ in Task { await NotificationManager.refreshFromSettings() } }
        .onChange(of: reminderMinute)  { _, _ in Task { await NotificationManager.refreshFromSettings() } }
        .alert("Notifications are off", isPresented: $showNotifDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Turn on notifications for Scripture Memory in Settings.")
        }
    }

    private var displaySection: some View {
        TitledSection("Display") {
            Picker(selection: $cardAppearance) {
                ForEach(CardAppearance.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            } label: {
                rowLabel("Cards", "rectangle.on.rectangle")
            }
            .pickerStyle(.menu)
            if appIcon.canChange {
                NavigationLink {
                    AppIconPickerView()
                } label: {
                    HStack(spacing: 8) {
                        rowLabel("App icon", "square.grid.2x2")
                        Spacer()
                        Text(appIcon.settingsSummary)
                            .foregroundStyle(AppColour.grey)
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var privacySection: some View {
        TitledSection("Privacy") {
            Toggle(isOn: $shareUsage) {
                rowLabel("Share anonymous usage", "chart.bar")
            }
        }
        .onChange(of: shareUsage) { _, on in Analytics.setEnabled(on) }
    }

    private var dataSection: some View {
        TitledSection("Your data") {
            Button(action: exportToAnki) {
                rowLabel(exporting ? "Preparing deck…" : "Export to Anki", "square.and.arrow.up")
            }
            .disabled(exporting)
            Button(role: .destructive) {
                showResetSRSAlert = true
            } label: {
                rowLabel("Reset review progress", "arrow.counterclockwise")
                    .foregroundStyle(AppColour.wrong)
            }
        }
        .alert("Reset review progress?", isPresented: $showResetSRSAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset progress", role: .destructive) {
                SRSStore.shared.resetAll()
            }
        } message: {
            Text("This clears the review schedule and last practice date for every verse. Verses you've learnt stay marked as learnt. You can't undo this.")
        }
    }

    private var aboutSection: some View {
        AppSection(title: "About") {
            LabeledContent("Version", value: appVersionString)
            NavigationLink {
                AcknowledgmentsView()
            } label: {
                Text("Acknowledgements")
            }
            Link(destination: URL(string: "https://joelwongjy.github.io/scripture-memory-privacy/")!) {
                HStack {
                    Text("Privacy policy").foregroundStyle(AppColour.ink)
                    Spacer()
                    RowChevron()
                }
            }
            Text("Made with God's ❤️ for The Navigators")
                .font(.footnote)
                .foregroundStyle(AppColour.grey)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .listRowSeparator(.hidden)
        }
    }

    private func exportToAnki() {
        guard !exporting else { return }
        let decks = AnkiExporter.decks(for: bibleVersion)
        guard !decks.isEmpty else {
            nothingToExport = true
            return
        }
        exporting = true
        Task {
            defer { exporting = false }
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    try AnkiExporter.exportFile(decks)
                }.value
                exportedFile = ExportedFile(url: url)
            } catch {
                exportFailed = true
            }
        }
    }

    private func logSetting(_ setting: String, _ value: String) {
        Analytics.log(.settingChanged(setting: setting, value: value))
    }

    private func logSettingOnceSettled(_ setting: String, _ value: String) {
        settlingLogs[setting]?.cancel()
        settlingLogs[setting] = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            logSetting(setting, value)
        }
    }

    /// A settings-row label with the SF Symbol pinned to a uniform 24pt column,
    /// so every row's glyph aligns and every title shares one inset. Keeps the
    /// system `Label` layout, so spacing and the accent tint match iOS defaults.
    private func rowLabel(_ title: String, _ systemImage: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage).frame(width: 24, alignment: .center)
        }
    }

    /// A "icon + title … value [− +]" row. The icon column (via `rowLabel`) keeps
    /// the two titles aligned and the icon vertically centred with the title.
    private func capRow(icon: String, title: String,
                        binding: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 0) {
            rowLabel(title, icon)
            Spacer(minLength: 8)
            CountStepper(title: title, value: binding, range: range)
        }
    }

    /// Two-way bridge between the persisted hour/minute and the DatePicker's Date.
    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(from: DateComponents(hour: reminderHour, minute: reminderMinute)) ?? Date()
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                reminderHour   = c.hour   ?? NotificationManager.defaultHour
                reminderMinute = c.minute ?? NotificationManager.defaultMinute
            }
        )
    }

    /// On enable: ask permission, then schedule (or revert + explain if denied).
    /// On disable: cancel the pending reminder.
    private func handleReminderToggle(_ on: Bool) {
        if on {
            Task {
                let granted = await NotificationManager.requestAuthorization()
                if granted {
                    await NotificationManager.refreshFromSettings()
                } else {
                    reminderEnabled = false
                    showNotifDeniedAlert = true
                }
            }
        } else {
            NotificationManager.cancelDailyReminder()
        }
    }

    /// App marketing version (+ build) read from the bundle so it always tracks
    /// the shipped build instead of a hardcoded string.
    private var appVersionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build   = info?["CFBundleVersion"] as? String
        if let build, !build.isEmpty, build != version {
            return "\(version) (\(build))"
        }
        return version
    }
}

#Preview {
    NavigationStack { SettingsView() }
}

private struct ExportedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private extension View {
    /// `onChange` with only one form. It has several, and a long chain of them makes
    /// the compiler try every combination until it gives up.
    func onNewValue<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        onChange(of: value) { _, new in action(new) }
    }
}
