import Darwin
import Foundation

/// Memory held by one app, with all its helper processes added up.
public struct AppMemory: Sendable, Identifiable, Equatable {
    public let name: String
    public let path: String
    public let mb: Double
    public var id: String { path }
}

public enum AppMemoryReader {
    /// The apps holding the most memory, biggest first. `minMB` hides small ones.
    public static func topApps(minMB: Double = 300, limit: Int = 8) -> [AppMemory] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var total: [String: Double] = [:]
        var buf = [CChar](repeating: 0, count: 4096)
        for pid in pids.prefix(Int(n)) where pid > 0 {
            guard proc_pidpath(pid, &buf, UInt32(buf.count)) > 0,
                  let app = appBundlePath(String(decoding: buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)),
                  let mb = MemoryReader.footprintMB(pid: pid) else { continue }
            total[app, default: 0] += mb
        }
        return total.filter { $0.value >= minMB }
            .map { AppMemory(name: ((($0.key as NSString).lastPathComponent) as NSString).deletingPathExtension, path: $0.key, mb: $0.value) }
            .sorted { $0.mb > $1.mb }
            .prefix(limit).map { $0 }
    }

    /// "/Applications/Google Chrome.app" for a helper deep inside it. nil for system programs.
    public static func appBundlePath(_ exe: String) -> String? {
        guard !exe.hasPrefix("/System/"), !exe.hasPrefix("/usr/"),
              let r = exe.range(of: ".app/") ?? (exe.hasSuffix(".app") ? exe.range(of: ".app", options: .backwards) : nil)
        else { return nil }
        let path = String(exe[..<r.upperBound])
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}

/// One running process with its memory footprint.
public struct ProcessMemory: Sendable, Identifiable, Equatable {
    public let pid: Int32
    public let name: String
    public let app: String      // the .app it belongs to, or ""
    public let mb: Double
    public var id: Int32 { pid }
}

public enum ProcessReader {
    /// Every process of this user that can be read. Root and system processes are not readable.
    public static func all() -> [ProcessMemory] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var out: [ProcessMemory] = []
        var path = [CChar](repeating: 0, count: 4096)
        var name = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(Int(n)) where pid > 0 {
            guard let mb = MemoryReader.footprintMB(pid: pid) else { continue }
            let len = proc_name(pid, &name, UInt32(name.count))
            let n = len > 0 ? String(decoding: name.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self) : "pid \(pid)"
            var app = ""
            if proc_pidpath(pid, &path, UInt32(path.count)) > 0,
               let p = AppMemoryReader.appBundlePath(String(decoding: path.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)) {
                app = ((p as NSString).lastPathComponent as NSString).deletingPathExtension
            }
            out.append(ProcessMemory(pid: pid, name: n, app: app, mb: mb))
        }
        return out
    }
}
