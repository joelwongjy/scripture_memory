//
//  ScriptureMemoryApp.swift
//  Scripture Memory
//
//  The top-level definition of the Scripture Memory app.
//

import SwiftUI
import TipKit

@main
struct ScriptureMemoryApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Before anything else: the stores below read their defaults on first
        // access and cache them, so progress has to be moved onto the permanent
        // card ids while nothing has loaded yet. No-op after the first launch.
        IdentityMigration.runIfNeeded()
        SettingsSync.shared.start()
        // Likewise before any view reads the cap: carries a deliberately-chosen
        // per-day new-card setting onto the day/week keys, so the new 2-a-week
        // default only lands on people who never picked one.
        NewCardCap.migrateIfNeeded()
        _ = UserPackStore.shared
        Analytics.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .font(.body)
                .borderlessOnMac()
                .task {
                    try? Tips.configure()
                    // Re-arm the week of daily reminders from saved settings, in
                    // case permission or the time changed while we were closed.
                    await NotificationManager.refreshFromSettings()
                    // Pick up any published verse corrections. Writes a cache
                    // file and nothing else — this launch keeps the catalog it
                    // started with, and the next one reads the new one. See
                    // `VerseCatalog`. No-op unless Supabase is configured.
                    await VerseCatalog.refreshIfNeeded()
                }
        }
        .commands { TabCommands() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                AppIconManager.shared.syncWithCurrentPack()
                // Also on resume, not just on launch. `.task` above runs once per
                // cold start, and iOS keeps apps suspended for days — so relying
                // on it alone meant a published correction needed two launches to
                // appear: one to download it, another to read it. Fetching here
                // means the cache is usually already current by the time the app
                // is next started cold, leaving one restart instead of two.
                //
                // Still only writes the cache; nothing changes mid-session. See
                // `VerseCatalog`.
                Task { await VerseCatalog.refreshIfNeeded() }
            }
            // Re-arm the reminder window on backgrounding so its pre-scheduled
            // due counts reflect any reviews just completed.
            if phase == .background {
                Task { await NotificationManager.refreshFromSettings() }
            }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        AppFont.register()
        return true
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        guard let bounds = window?.windowScene?.screen.bounds,
              min(bounds.width, bounds.height) >= AppLayout.rotatingScreenWidth else { return .portrait }
        return .allButUpsideDown
    }
}
