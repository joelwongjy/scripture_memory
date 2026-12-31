import Foundation
import UIKit

/// Selectable app icons: the Warm Linen collection pouch by default, plus one
/// icon per bundled pack matching its printed cover design.
enum AppIconOption: String, CaseIterable, Identifiable {
    case `default`      = "default"
    case pouchDark      = "pouch_dark"
    case pouchLight     = "pouch_light"
    case fiveAssurances = "five_assurances"
    case tms60          = "tms_60"
    case dep1           = "dep_1"
    case dep2           = "dep_2"
    case dep3           = "dep_3"
    case dep4           = "dep_4"
    case dep5           = "dep_5"
    case dep6           = "dep_6"
    case dep7           = "dep_7"
    case dep8           = "dep_8"
    case tms180S1       = "tms_180_s1"
    case tms180S2       = "tms_180_s2"
    case tms180S3       = "tms_180_s3"
    case tms180S4       = "tms_180_s4"
    case tms180S5       = "tms_180_s5"

    var id: String { rawValue }

    /// Name passed to `UIApplication.shared.setAlternateIconName(_:)`.
    /// `nil` selects the primary app icon (`scripture-memory.icon`).
    var alternateIconName: String? {
        switch self {
        case .default:        return nil
        case .pouchDark:      return "AppIcon-PouchDark"
        case .pouchLight:     return "AppIcon-PouchLight"
        case .fiveAssurances: return "AppIcon-5Assurances"
        case .tms60:          return "AppIcon-TMS60"
        case .dep1:           return "AppIcon-DEP1"
        case .dep2:           return "AppIcon-DEP2"
        case .dep3:           return "AppIcon-DEP3"
        case .dep4:           return "AppIcon-DEP4"
        case .dep5:           return "AppIcon-DEP5"
        case .dep6:           return "AppIcon-DEP6"
        case .dep7:           return "AppIcon-DEP7"
        case .dep8:           return "AppIcon-DEP8"
        case .tms180S1:       return "AppIcon-TMS180-S1"
        case .tms180S2:       return "AppIcon-TMS180-S2"
        case .tms180S3:       return "AppIcon-TMS180-S3"
        case .tms180S4:       return "AppIcon-TMS180-S4"
        case .tms180S5:       return "AppIcon-TMS180-S5"
        }
    }

    var previewAssetName: String { "IconPreview-\(rawValue)" }

    /// Exact pack name in `verseData.json`, or `nil` for the Default pouch icon.
    var packName: String? {
        switch self {
        case .default, .pouchDark, .pouchLight: return nil
        case .fiveAssurances: return "5 Assurances"
        case .tms60:          return "TMS 60"
        case .dep1:           return "DEP 1: Assurance of Salvation"
        case .dep2:           return "DEP 2: Quiet Time"
        case .dep3:           return "DEP 3: The Word"
        case .dep4:           return "DEP 4: Prayer"
        case .dep5:           return "DEP 5: Fellowship"
        case .dep6:           return "DEP 6: Witnessing"
        case .dep7:           return "DEP 7: The Lordship of Christ"
        case .dep8:           return "DEP 8: World Vision"
        case .tms180S1:       return "TMS 180: Getting to Know God"
        case .tms180S2:       return "TMS 180: Growing in Love"
        case .tms180S3:       return "TMS 180: Growing in Faith"
        case .tms180S4:       return "TMS 180: Walking in Victory"
        case .tms180S5:       return "TMS 180: Sharing Christ with Others"
        }
    }

    /// Display label in Settings: pouch variant name or the pack's own name.
    var displayName: String {
        switch self {
        case .default:    return "Default"
        case .pouchDark:  return "Obsidian"
        case .pouchLight: return "White"
        default:          return packName ?? "Default"
        }
    }

    /// Compact label for the Settings value column.
    var shortLabel: String {
        switch self {
        case .default:    return "Default"
        case .pouchDark:  return "Obsidian"
        case .pouchLight: return "White"
        case .tms180S1:   return "TMS 180 S1"
        case .tms180S2: return "TMS 180 S2"
        case .tms180S3: return "TMS 180 S3"
        case .tms180S4: return "TMS 180 S4"
        case .tms180S5: return "TMS 180 S5"
        default:
            if let name = packName, name.hasPrefix("DEP "), let colon = name.firstIndex(of: ":") {
                return String(name[..<colon])
            }
            return displayName
        }
    }

    static let pouchOptions:  [AppIconOption] = [.default, .pouchDark, .pouchLight]
    static let coreOptions:   [AppIconOption] = [.fiveAssurances, .tms60]
    static let depOptions:    [AppIconOption] = [.dep1, .dep2, .dep3, .dep4, .dep5, .dep6, .dep7, .dep8]
    static let tms180Options: [AppIconOption] = [.tms180S1, .tms180S2, .tms180S3, .tms180S4, .tms180S5]

    static func forPackName(_ packName: String?) -> AppIconOption {
        guard let packName, !packName.isEmpty else { return .default }
        return allCases.first { $0.packName == packName } ?? .default
    }

    static func fromAlternateIconName(_ name: String?) -> AppIconOption {
        guard let name else { return .default }
        return allCases.first { $0.alternateIconName == name } ?? .default
    }
}

/// Manages manual app-icon selection and optional automatic syncing with the
/// pack the user is currently memorizing.
@MainActor
final class AppIconManager: ObservableObject {

    static let shared = AppIconManager()

    var canChange: Bool { UIApplication.shared.supportsAlternateIcons }

    static let matchCurrentPackKey = "appIcon.matchCurrentPack"
    static let noticeKey           = "appIcon.homeNoticeSeen.v1"

    @Published private(set) var activeIcon: AppIconOption
    @Published private(set) var matchCurrentPack: Bool

    private let defaults: UserDefaults

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.matchCurrentPack = defaults.bool(forKey: Self.matchCurrentPackKey)
        self.activeIcon = AppIconOption.fromAlternateIconName(UIApplication.shared.alternateIconName)
    }

    var settingsSummary: String {
        matchCurrentPack ? "Current pack" : activeIcon.shortLabel
    }

    func refreshFromSystem() {
        let current = AppIconOption.fromAlternateIconName(UIApplication.shared.alternateIconName)
        if current != activeIcon { activeIcon = current }
    }

    func select(_ icon: AppIconOption) {
        defaults.set(true, forKey: Self.noticeKey)
        if matchCurrentPack {
            matchCurrentPack = false
            defaults.set(false, forKey: Self.matchCurrentPackKey)
        }
        apply(icon)
        Analytics.log(.settingChanged(setting: "appIcon", value: icon.rawValue))
    }

    func setMatchCurrentPack(_ enabled: Bool) {
        guard enabled != matchCurrentPack else { return }
        defaults.set(true, forKey: Self.noticeKey)
        matchCurrentPack = enabled
        defaults.set(enabled, forKey: Self.matchCurrentPackKey)
        Analytics.log(.settingChanged(setting: "appIconMatchPack", value: String(enabled)))
        if enabled {
            syncWithCurrentPack()
        }
    }

    /// Updates the app icon when **Match Current Pack** is enabled and the
    /// learning cursor has moved onto a different pack.
    func syncWithCurrentPack() {
        guard matchCurrentPack else { return }
        let target = AppIconOption.forPackName(LearningStore.shared.currentVerse?.packName)
        apply(target)
    }

    private func apply(_ icon: AppIconOption) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let targetName = icon.alternateIconName
        guard UIApplication.shared.alternateIconName != targetName else {
            activeIcon = icon
            return
        }
        UIApplication.shared.setAlternateIconName(targetName) { [weak self] error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if error == nil {
                    self.activeIcon = icon
                } else {
                    self.refreshFromSystem()
                }
            }
        }
    }
}
