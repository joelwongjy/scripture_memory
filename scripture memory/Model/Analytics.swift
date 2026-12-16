import Foundation
import os
import TelemetryDeck

@MainActor
protocol AnalyticsSink {
    func start()
    func stop()
    func send(_ event: AnalyticsEvent)
}

/// The one place events leave from. Nothing is sent once the user turns off
/// Share Anonymous Usage, which lives on this device only.
@MainActor
enum Analytics {
    static let shareUsageKey = "analytics.shareUsage"

    static var sinks: [AnalyticsSink] = {
        var sinks: [AnalyticsSink] = [TelemetryDeckSink()]
        #if DEBUG
        sinks.append(ConsoleSink())
        #endif
        return sinks
    }()

    private static var started = false
    private static let publicPacks = Set(packsNIV84.map(\.name) + [FavoritesStore.packName])

    static let shareUsageDefault = true

    static var isEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: shareUsageKey) == nil ? shareUsageDefault : defaults.bool(forKey: shareUsageKey)
    }

    static func start() {
        guard isEnabled, !started else { return }
        started = true
        sinks.forEach { $0.start() }
    }

    static func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: shareUsageKey)
        if enabled {
            start()
        } else if started {
            started = false
            sinks.forEach { $0.stop() }
        }
    }

    static func log(_ event: AnalyticsEvent) {
        guard started else { return }
        let safe = event.redactingPacks { !publicPacks.contains($0) }
        sinks.forEach { $0.send(safe) }
    }
}

final class TelemetryDeckSink: AnalyticsSink {
    private var pending: Task<Void, Never>?

    // Keep consent changes, initialization and navigation events in order.
    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let previous = pending
        pending = Task {
            await previous?.value
            await work()
        }
    }

    private var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    func start() {
        let config = TelemetryDeck.Config(appID: "0215C34A-0573-47A2-861A-A405B0F98961",
                                          namespace: "com.joelwong")
        let testMode = AnalyticsBuild.isTest(isSimulator: isSimulator,
                                             receiptName: Bundle.main.appStoreReceiptURL?.lastPathComponent)
        enqueue {
            guard Analytics.isEnabled else { return }
            let cache = DefaultEventCache(cacheLimit: 256)
            let transmitter = DefaultEventTransmitter(configuration: config, cache: cache,
                                                       logger: DefaultLogger(), transmitInterval: 30)
            await TelemetryDeck.setAnalyticsDisabled(false)
            do {
                try await TelemetryDeck.initialize(
                    configuration: config,
                    processors: TelemetryDeck.defaultProcessors(testMode: testMode ? true : nil),
                    cache: cache, transmitter: transmitter)
            } catch {
                Logger(subsystem: "joel.scripture-memory", category: "analytics").error("Could not initialize usage reporting")
            }
        }
    }

    func stop() {
        enqueue {
            await TelemetryDeck.setAnalyticsDisabled(true)
            await TelemetryDeck.terminate()
        }
    }

    func send(_ event: AnalyticsEvent) {
        enqueue {
            guard Analytics.isEnabled else { return }
            if case .screenViewed(let screen) = event {
                await TelemetryDeck.navigationPathChanged(to: screen.rawValue)
            } else {
                await TelemetryDeck.event(event.name, parameters: EventParameters(event.parameters))
            }
        }
    }
}

struct ConsoleSink: AnalyticsSink {
    private let logger = Logger(subsystem: "joel.scripture-memory", category: "analytics")

    func start() { logger.debug("analytics on") }
    func stop() { logger.debug("analytics off") }

    func send(_ event: AnalyticsEvent) {
        let params = event.parameters.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
        logger.debug("\(event.name, privacy: .public) \(params.joined(separator: " "), privacy: .public)")
    }
}
