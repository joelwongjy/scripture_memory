import Foundation

enum WordHints: String, CaseIterable {
    case fading
    case always
    case never

    static let storageKey = "wordHints.v1"
    static let hardModeKey = "hardMode"
    static let noticeKey = "wordHintsNoticeSeen.v1"

    static func saved(_ defaults: UserDefaults = .standard) -> WordHints {
        if let choice = WordHints(rawValue: defaults.string(forKey: storageKey) ?? "") { return choice }
        guard let hardMode = defaults.object(forKey: hardModeKey) as? Bool else { return .fading }
        return hardMode ? .never : .always
    }

    var displayName: String {
        switch self {
        case .fading: return "Fade as you learn"
        case .always: return "Always show"
        case .never:  return "Never show"
        }
    }

    var explanation: String {
        switch self {
        case .fading: return "Blanks disappear as you remember a verse for longer. They come back if you forget it."
        case .always: return "Show a blank for every word."
        case .never:  return "Show only the reference."
        }
    }

    static let mostFaded = 4

    /// 0 shows every blank, `mostFaded` none.
    func faded(_ state: SRSCardState?) -> Int {
        switch self {
        case .always: return 0
        case .never:  return Self.mostFaded
        case .fading:
            guard let state, state.phase == .review else { return 0 }
            if state.interval < 2 { return 1 }
            if state.interval < 7 { return 2 }
            return state.interval < 21 ? 3 : Self.mostFaded
        }
    }

    /// Each step takes blanks away and never brings back one that had gone.
    static func showsBlank(word index: Int, faded: Int) -> Bool {
        switch index % 4 {
        case 0:  return faded < 4
        case 1:  return faded < 2
        case 2:  return faded < 3
        default: return faded < 1
        }
    }

    static func notice(faded: Int) -> String? {
        switch faded {
        case 0:         return nil
        case mostFaded: return "You know this one well now, so there are no blanks."
        default:        return "You know this one better now, so there are fewer blanks."
        }
    }

    static func spoken(section: String, words: [String], revealed: Int) -> String {
        let left = max(0, words.count - revealed)
        let progress = left == 0 ? "Complete" : "\(left) \(left == 1 ? "word" : "words") left"
        return ([section] + (revealed > 0 ? [words.prefix(revealed).joined(separator: " ")] : []) + [progress])
            .joined(separator: ". ")
    }
}
