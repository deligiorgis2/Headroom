import Foundation
import Testing
@testable import HeadroomKit

@Test func historyKeepsOnlyTheLimit() {
    var h = History(limit: 3)
    for i in 0..<5 { h.add(Sample(time: Date(timeIntervalSince1970: Double(i)), resolveMB: Double(i), swapMB: 0)) }
    #expect(h.samples.count == 3)
    #expect(h.last?.resolveMB == 4)
}

@Test func titleShowsWarningAboveLimit() {
    let s = Sample(time: .now, resolveMB: 8192, swapMB: 1024)
    #expect(MemoryReader.resolveTitle(for: s, warnMB: 7500).hasPrefix("⚠"))
    #expect(!MemoryReader.resolveTitle(for: s, warnMB: 9000).hasPrefix("⚠"))
}

@Test func readsOwnFootprintAndSwap() {
    #expect((MemoryReader.footprintMB(pid: getpid()) ?? 0) > 1)
    #expect(MemoryReader.swapUsedMB() >= 0)
}

@Test func findsAppBundleOfHelper() {
    #expect(AppMemoryReader.appBundlePath("/Applications/Google Chrome.app/Contents/Frameworks/X.framework/Helper") == "/Applications/Google Chrome.app")
    #expect(AppMemoryReader.appBundlePath("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder") == nil)
    #expect(AppMemoryReader.appBundlePath("/usr/bin/python3") == nil)
}

@Test func listsAtLeastOneApp() {
    #expect(!AppMemoryReader.topApps(minMB: 1).isEmpty)
}

@Test func listsProcessesWithNames() {
    let all = ProcessReader.all()
    #expect(all.count > 5)
    #expect(all.allSatisfy { !$0.name.isEmpty })
    #expect(all.contains { $0.pid == getpid() })
}

@Test func systemFreeMemoryIsBetweenZeroAndTotal() {
    let f = MemoryReader.systemFreeMB()
    #expect(f > 0 && f < 1_048_576)
}

@Test func titleWithoutResolveShowsFreeMemory() {
    let s = Sample(time: .now, resolveMB: 0, swapMB: 2048, freeMB: 6144)
    #expect(MemoryReader.title(for: s, warnMB: 10240) == "Free 6.0G · S 2.0G")
}

@Test func titleCanShowUsedInsteadOfFree() {
    let s = Sample(time: .now, resolveMB: 0, swapMB: 2048, freeMB: 6144)
    #expect(MemoryReader.title(for: s, warnMB: 10240, showUsed: true, totalMB: 16384) == "Used 10.0G · S 2.0G")
}
