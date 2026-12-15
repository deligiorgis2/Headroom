import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage("warnGB") private var warnGB = 10.0
    @AppStorage("notify") private var notify = true
    @AppStorage("memoryView") private var memoryView = "used"
    @AppStorage("showResolve") private var showResolve = true
    @AppStorage("showSystem") private var showSystem = true
    @AppStorage("showSwap") private var showSwap = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var height: CGFloat?

    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginError = nil }
                        catch { loginError = error.localizedDescription; launchAtLogin = SMAppService.mainApp.status == .enabled }
                    }
                if let loginError { Text(loginError).foregroundStyle(.red).font(.caption) }
            }
            Section("Menu bar") {
                Toggle("Resolve (while it runs)", isOn: $showResolve)
                Toggle(memoryView == "used" ? "Used memory of the Mac" : "Free memory of the Mac", isOn: $showSystem)
                Toggle("Swap", isOn: $showSwap)
                if !showResolve && !showSystem && !showSwap {
                    Text("All off: only the icon is shown.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Display") {
                Picker("Mac memory", selection: $memoryView) {
                    Text("Used").tag("used")
                    Text("Free").tag("free")
                }
                .pickerStyle(.segmented)
                Text(memoryView == "used" ? "Shows how much memory the whole Mac is using, like Resolve and Swap."
                                          : "Shows how much memory the whole Mac still has available.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Warning") {
                Stepper(value: $warnGB, in: 3...14, step: 0.5) { Text("Limit: \(warnGB, specifier: "%.1f") GB") }
                Toggle("Notify when Resolve passes the limit", isOn: $notify)
            }
        }
        .formStyle(.grouped)
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.never)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height.rounded(.up) } action: { _, new in
            if abs(new - (height ?? 0)) >= 1 { height = new }
        }
        .frame(width: 380, height: height)
    }
}
