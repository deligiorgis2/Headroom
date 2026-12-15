import SwiftUI
import UserNotifications

@main
struct HeadroomApp: App {
    @State private var monitor = Monitor()
    @AppStorage("showResolve") private var showResolve = true
    @AppStorage("showSystem") private var showSystem = true
    @AppStorage("showSwap") private var showSwap = true
    @AppStorage("memoryView") private var memoryView = "used"

    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(monitor: monitor)
        } label: {
            Image(nsImage: MenuBarLabel.image(monitor.labelItems(resolve: showResolve, system: showSystem, swap: showSwap)))
                .task { monitor.start() }
        }
        .menuBarExtraStyle(.window)

        Window("Processes", id: "processes") { ProcessesView(monitor: monitor) }
            .defaultSize(width: 640, height: 480)

        Settings { SettingsView() }
    }
}
