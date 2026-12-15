import Darwin
import Foundation

/// One reading: how much memory Resolve holds and how full the swap is.
public struct Sample: Sendable, Equatable {
    public let time: Date
    public let resolveMB: Double
    public let swapMB: Double
    /// Memory the whole Mac still has available: total minus what Activity Monitor calls "Memory Used".
    public let freeMB: Double
    public init(time: Date, resolveMB: Double, swapMB: Double, freeMB: Double = 0) {
        self.time = time; self.resolveMB = resolveMB; self.swapMB = swapMB; self.freeMB = freeMB
    }
}

public enum MemoryReader {
    /// Physical footprint of a process in MB, the number Activity Monitor calls "Memory".
    public static func footprintMB(pid: pid_t) -> Double? {
        var info = rusage_info_v4()
        let ok = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        guard ok == 0 else { return nil }
        return Double(info.ri_phys_footprint) / 1_048_576
    }

    /// Swap in use, in MB.
    public static func swapUsedMB() -> Double {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return 0 }
        return Double(usage.xsu_used) / 1_048_576
    }

    /// Installed RAM in MB.
    public static func totalMB() -> Double {
        var total: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname("hw.memsize", &total, &size, nil, 0) == 0 else { return 0 }
        return Double(total) / 1_048_576
    }

    /// Free memory of the whole Mac, in MB: total RAM minus app memory, wired and compressed,
    /// the same sum Activity Monitor shows as "Memory Used".
    public static func systemFreeMB() -> Double {
        var total: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname("hw.memsize", &total, &size, nil, 0) == 0 else { return 0 }
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let page = Double(getpagesize())
        let used = (Double(stats.internal_page_count) - Double(stats.purgeable_count)
                    + Double(stats.wire_count) + Double(stats.compressor_page_count)) * page
        return max(0, (Double(total) - used) / 1_048_576)
    }

    /// Text for the menu bar: "R 6.7G · S 6.5G".
    public static func title(for s: Sample, warnMB: Double, showUsed: Bool = false, totalMB: Double = 0) -> String {
        let value = showUsed ? max(0, totalMB - s.freeMB) : s.freeMB
        return String(format: "%@ %.1fG · S %.1fG", showUsed ? "Used" : "Free", value / 1024, s.swapMB / 1024)
    }

    public static func resolveTitle(for s: Sample, warnMB: Double) -> String {
        let mark = s.resolveMB >= warnMB ? "⚠ " : ""
        return String(format: "%@R %.1fG · S %.1fG", mark, s.resolveMB / 1024, s.swapMB / 1024)
    }
}
