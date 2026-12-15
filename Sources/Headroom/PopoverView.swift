import Charts
import HeadroomKit
import SwiftUI

struct PopoverView: View {
    var monitor: Monitor
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 24) {
                figure("Resolve", monitor.history.last?.resolveMB, .blue, closed: !monitor.resolveRunning)
                figure(monitor.showUsed ? "Used" : "Free", monitor.history.last.map(monitor.system), .green)
                figure("Swap", monitor.history.last?.swapMB, .orange)
            }
            if monitor.history.samples.count < 2 {
                ContentUnavailableView("Collecting data", systemImage: "chart.xyaxis.line")
                    .frame(height: 160)
            } else {
                chart.frame(height: 160)
            }
            if monitor.resolveRunning, let r = monitor.history.last?.resolveMB, r >= monitor.warnGB * 1024 {
                Label("Over the limit: restart Resolve", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            if let note = monitor.lastResetNote {
                Label(note, systemImage: "info.circle").foregroundStyle(.secondary)
            }
            HStack {
                Button { monitor.resetProject() } label: {
                    if monitor.resetting { ProgressView().controlSize(.small) }
                    else { Label("Reset project", systemImage: "arrow.counterclockwise") }
                }
                .buttonStyle(.bordered)
                .disabled(!monitor.resolveRunning || monitor.resetting)
                .help("Saves, closes and reopens the project. Frees some memory, only while Resolve is still small.")
                Button { monitor.restartResolve() } label: { Label("Restart Resolve", systemImage: "arrow.triangle.2.circlepath") }
                .buttonStyle(.borderedProminent)
                .disabled(!monitor.resolveRunning || monitor.resetting)
                .help("Saves, quits and reopens Resolve. Frees all of its memory.")
                Spacer()
                Button { NSApp.activate(); openWindow(id: "processes") } label: { Label("Processes", systemImage: "list.bullet.rectangle") }
                Button { NSApp.activate(); openSettings() } label: { Label("Settings", systemImage: "gearshape") }
                Button { NSApp.terminate(nil) } label: { Label("Quit", systemImage: "power") }
            }
            .labelStyle(.titleAndIcon)
        }
        .padding(16)
        .frame(width: 640)
    }

    private func figure(_ name: String, _ mb: Double?, _ color: Color, closed: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(closed ? "Closed" : (mb.map { String(format: "%.1f GB", $0 / 1024) } ?? "–"))
                .font(.title.weight(.semibold)).monospacedDigit().foregroundStyle(color)
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var chart: some View {
        let s = Array(monitor.history.samples.suffix(360))   // last 30 minutes
        return Chart {
            ForEach(s, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("GB", p.resolveMB / 1024), series: .value("S", "Resolve"))
                    .foregroundStyle(.blue)
                LineMark(x: .value("Time", p.time), y: .value("GB", p.swapMB / 1024), series: .value("S", "Swap"))
                    .foregroundStyle(.orange)
                LineMark(x: .value("Time", p.time), y: .value("GB", monitor.system(p) / 1024), series: .value("S", "System"))
                    .foregroundStyle(.green)
            }
            RuleMark(y: .value("Limit", monitor.warnGB)).foregroundStyle(.red.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .chartYScale(domain: 0...max(10, (s.map { max($0.resolveMB, $0.swapMB, monitor.system($0)) }.max() ?? 0) / 1024 + 1))
        .chartYAxis { AxisMarks(position: .leading) { v in
            AxisGridLine(); AxisValueLabel { if let g = v.as(Double.self) { Text("\(Int(g)) GB") } } } }
    }
}
