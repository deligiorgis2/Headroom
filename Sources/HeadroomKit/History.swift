import Foundation

/// The last readings, oldest first. Keeps a fixed window so the chart stays cheap.
public struct History: Sendable {
    public private(set) var samples: [Sample] = []
    public let limit: Int
    public init(limit: Int = 2880) { self.limit = limit }   // 4 hours at 5 s

    public mutating func add(_ s: Sample) {
        samples.append(s)
        if samples.count > limit { samples.removeFirst(samples.count - limit) }
    }
    public var last: Sample? { samples.last }
}
