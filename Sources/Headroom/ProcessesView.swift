import AppKit
import Darwin
import HeadroomKit
import SwiftUI

struct ProcessesView: View {
    var monitor: Monitor
    @State private var rows: [ProcessMemory] = []
    @State private var sortOrder = [KeyPathComparator(\ProcessMemory.mb, order: .reverse)]
    @State private var search = ""
    @State private var selection = Set<Int32>()

    private var shown: [ProcessMemory] {
        let f = search.isEmpty ? rows : rows.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.app.localizedCaseInsensitiveContains(search)
        }
        return f.sorted(using: sortOrder)
    }

    private var hogsList: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Apps using the most memory").font(.headline)
                Spacer()
                Button("Quit all", role: .destructive) { monitor.quitAllHogs() }
                    .controlSize(.small).disabled(monitor.hogs.isEmpty)
                    .help("Quits every app in this list. Resolve, Finder and Claude are never in it.")
            }
            if monitor.hogs.isEmpty {
                Text("Nothing above 300 MB").foregroundStyle(.secondary)
            }
            ForEach(monitor.hogs) { app in
                HStack {
                    Text(app.name)
                    Spacer()
                    Text(String(format: "%.1f GB", app.mb / 1024)).monospacedDigit().foregroundStyle(.secondary)
                    Button("Quit") { monitor.quit(app) }.controlSize(.small)
                }
            }
        }
        .padding(12)
        .contentShape(Rectangle())
        .onTapGesture { selection.removeAll() }
    }

    var body: some View {
        VStack(spacing: 0) {
            hogsList
            Divider()
            table
        }
        .frame(minWidth: 560, minHeight: 480)
        .onExitCommand { selection.removeAll() }
    }

    private var table: some View {
        Table(shown, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name)
            TableColumn("App", value: \.app) { Text($0.app).foregroundStyle(.secondary) }
            TableColumn("PID", value: \.pid) { Text(String($0.pid)).monospacedDigit().foregroundStyle(.secondary) }
                .width(70)
            TableColumn("Memory", value: \.mb) { Text(format($0.mb)).monospacedDigit() }
                .width(90)
        }
        .contextMenu(forSelectionType: Int32.self) { ids in
            if !ids.isEmpty {
                Button("Quit") { kill(ids, force: false) }
                Button("Force Kill", role: .destructive) { kill(ids, force: true) }
            }
        }
        .searchable(text: $search, prompt: "Search")
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text(selection.isEmpty
                     ? "\(shown.count) processes · total \(format(shown.reduce(0) { $0 + $1.mb })) · your processes only"
                     : "\(selection.count) selected · \(format(rows.filter { selection.contains($0.pid) }.reduce(0) { $0 + $1.mb }))")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { kill(selection, force: false) }.disabled(selection.isEmpty)
                    .help("Asks the process to quit (SIGTERM)")
                Button("Force Kill", role: .destructive) { kill(selection, force: true) }.disabled(selection.isEmpty)
                    .help("Kills it at once (SIGKILL). Unsaved work in it is lost.")
            }
            .controlSize(.small).padding(8)
            .background(.bar)
            .contentShape(Rectangle())
            .onTapGesture { selection.removeAll() }
        }
        .task {
            while !Task.isCancelled {
                rows = await Task.detached { ProcessReader.all() }.value
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private static let careful: Set<String> = ["Resolve", "DaVinci Resolve", "Finder", "Claude", "claude", "Headroom", "WindowServer", "Dock"]

    private func kill(_ ids: Set<Int32>, force: Bool) {
        let targets = rows.filter { ids.contains($0.pid) }
        guard !targets.isEmpty else { return }
        let risky = targets.filter { Self.careful.contains($0.name) || Self.careful.contains($0.app) }
        let alert = NSAlert()
        alert.messageText = (force ? "Force kill " : "Quit ") + "\(targets.count) process" + (targets.count == 1 ? "?" : "es?")
        var info = targets.prefix(12).map { "\($0.name) (\(format($0.mb)))" }.joined(separator: "\n")
        if targets.count > 12 { info += "\n… and \(targets.count - 12) more" }
        if !risky.isEmpty {
            info += "\n\nCareful: " + Set(risky.map { $0.app.isEmpty ? $0.name : $0.app }).sorted().joined(separator: ", ")
                + " is part of the selection. Quitting it can end your session or lose unsaved work."
        }
        alert.informativeText = info
        alert.alertStyle = risky.isEmpty ? .warning : .critical
        alert.addButton(withTitle: force ? "Force Kill" : "Quit"); alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for t in targets { Darwin.kill(t.pid, force ? SIGKILL : SIGTERM) }
        selection.removeAll()
        Task { try? await Task.sleep(for: .seconds(1)); rows = await Task.detached { ProcessReader.all() }.value }
    }

    private func format(_ mb: Double) -> String {
        mb >= 1024 ? String(format: "%.2f GB", mb / 1024) : String(format: "%.0f MB", mb)
    }
}
