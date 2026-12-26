import SwiftUI
import UserNotifications

@main
struct AvisosApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = ReminderStore.shared
    @StateObject private var player = VoicePlayer.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(player)
                .environment(\.locale, .spanish)
                .environment(\.calendar, .spanish)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await store.refresh(); await PruebaAlarma.run() }
            }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
        return true
    }
}
