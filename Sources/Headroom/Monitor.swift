import AppKit
import HeadroomKit
import Observation
import UserNotifications

/// Reads Resolve's memory every 5 seconds, keeps the history, and can reopen the project.
@Observable
final class Monitor {
    static let resolveBundleID = "com.blackmagic-design.DaVinciResolve"

    private(set) var history = History()
    private(set) var resolveRunning = false
    private(set) var resetting = false
    private(set) var lastResetNote: String?
    private(set) var hogs: [AppMemory] = []
    @ObservationIgnored private var tickCount = 0

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var warned = false

    /// Third figure in the menu bar, popover and chart: what the Mac uses ("used") or has left ("free").
    var showUsed: Bool { (UserDefaults.standard.string(forKey: "memoryView") ?? "used") == "used" }
    let totalMB = MemoryReader.totalMB()
    /// The value behind that third figure, for one reading.
    func system(_ s: Sample) -> Double { showUsed ? max(0, totalMB - s.freeMB) : s.freeMB }

    var warnGB: Double { UserDefaults.standard.object(forKey: "warnGB") as? Double ?? 10 }

    func start() {
        guard timer == nil else { return }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    var title: String {
        guard let s = history.last else { return "Headroom" }
        return resolveRunning ? MemoryReader.resolveTitle(for: s, warnMB: warnGB * 1024)
                              : MemoryReader.title(for: s, warnMB: warnGB * 1024, showUsed: showUsed, totalMB: totalMB)
    }

    /// The menu bar label: a small caption over a value, per figure the person turned on.
    /// Resolve only appears while it runs. Empty when everything is off or nothing is read yet.
    func labelItems(resolve: Bool, system: Bool, swap: Bool) -> [(caption: String, value: String)] {
        guard let s = history.last else { return [] }
        func g(_ mb: Double) -> String { String(format: "%.1fG", mb / 1024) }
        var items: [(caption: String, value: String)] = []
        if resolve, resolveRunning {
            items.append(("RESOLVE", (s.resolveMB >= warnGB * 1024 ? "⚠ " : "") + g(s.resolveMB)))
        }
        if system { items.append((showUsed ? "USED" : "FREE", g(self.system(s)))) }
        if swap { items.append(("SWAP", g(s.swapMB))) }
        return items
    }

    private func tick() {
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: Self.resolveBundleID).first
        resolveRunning = app != nil
        let mb = app.flatMap { MemoryReader.footprintMB(pid: $0.processIdentifier) } ?? 0
        history.add(Sample(time: .now, resolveMB: mb, swapMB: MemoryReader.swapUsedMB(), freeMB: MemoryReader.systemFreeMB()))
        notifyIfNeeded(mb)
        if tickCount % 2 == 0 { hogs = Self.quittable(AppMemoryReader.topApps()) }
        tickCount += 1
    }

    /// Never offered for quitting: Resolve, this app, Finder, and Claude (it runs this very Mac session).
    private static let protectedNames: Set<String> = ["DaVinci Resolve", "Headroom", "Finder", "Claude", "claude"]
    private static func quittable(_ apps: [AppMemory]) -> [AppMemory] { apps.filter { !protectedNames.contains($0.name) } }

    var hogsTotalGB: Double { hogs.reduce(0) { $0 + $1.mb } / 1024 }

    func quit(_ app: AppMemory) {
        for r in NSWorkspace.shared.runningApplications where r.bundleURL?.path == app.path { r.terminate() }
        hogs.removeAll { $0.id == app.id }
    }

    func quitAllHogs() {
        guard !hogs.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Quit \(hogs.count) apps?"
        alert.informativeText = hogs.map { "\($0.name) (\(String(format: "%.1f", $0.mb / 1024)) GB)" }.joined(separator: "\n")
        alert.addButton(withTitle: "Quit"); alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        hogs.forEach(quit)
    }

    /// One notification when Resolve crosses the limit; re-armed once it drops well below.
    private func notifyIfNeeded(_ mb: Double) {
        let limit = warnGB * 1024
        if mb >= limit, !warned, UserDefaults.standard.object(forKey: "notify") as? Bool ?? true {
            warned = true
            let c = UNMutableNotificationContent()
            c.title = "Resolve is using \(String(format: "%.1f", mb / 1024)) GB"
            c.body = "Reset the project to free memory before the next batch."
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "warn", content: c, trigger: nil))
        } else if mb < limit - 1024 { warned = false }
    }

    private nonisolated static let python = "/Applications/DaVinci Resolve/DaVinci Resolve.app/Contents/Resources/ResolvePython/ResolvePython"

    /// Saves, then quits Resolve and opens it again. This is the only thing that frees
    /// all of its memory: the stabilizer's buffers survive a project reset.
    func restartResolve() {
        guard !resetting, let script = Bundle.main.url(forResource: "reset_project", withExtension: "py"),
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: Self.resolveBundleID).first else { return }
        let alert = NSAlert()
        alert.messageText = "Restart Resolve?"
        alert.informativeText = "The project is saved first, then Resolve quits and opens again. Do not do this during a stabilization."
        alert.addButton(withTitle: "Restart"); alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        resetting = true; lastResetNote = "Saving…"
        let url = app.bundleURL
        Task.detached {
            let saved = Self.run(Self.python, [script.path, "save"])
            guard saved == "OK" else {
                await MainActor.run { self.resetting = false; self.lastResetNote = "Not restarted: " + (saved.isEmpty ? "no answer from Resolve" : saved) }
                return
            }
            await MainActor.run { self.lastResetNote = "Quitting Resolve…"; app.terminate() }
            var waited = 0
            while !app.isTerminated && waited < 180 { try? await Task.sleep(for: .seconds(1)); waited += 1 }
            await MainActor.run {
                if app.isTerminated, let url {
                    self.lastResetNote = "Opening Resolve…"
                    NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                } else { self.lastResetNote = "Resolve did not quit in 3 minutes. Use Force Quit." }
                self.resetting = false
            }
        }
    }

    /// Saves, closes and reopens the current project with Resolve's own Python.
    func resetProject() {
        guard !resetting, let script = Bundle.main.url(forResource: "reset_project", withExtension: "py") else { return }
        resetting = true; lastResetNote = nil
        let python = Self.python
        Task.detached {
            let out = Self.run(python, [script.path])
            await MainActor.run {
                self.resetting = false
                self.lastResetNote = out == "OK" ? "Project reopened" : (out.isEmpty ? "No answer from Resolve" : out)
            }
        }
    }

    private nonisolated static func run(_ path: String, _ args: [String]) -> String {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
        do { try p.run() } catch { return "Resolve's Python is missing" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? ""
    }
}
