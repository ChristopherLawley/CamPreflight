import Foundation

public enum Sample: Sendable {
    case frame(Size, pts: Double)
    case drop(discontinuity: Bool)
    case invalid
}

public enum End: String, Sendable, Error {
    case complete, cancelled, disconnected, interrupted, failed, busy, changed, denied
}

/// One clock for the test window, another (sample PTS) for inter-frame timing.
/// Constant storage even for a driver that delivers far more data than advertised.
public struct Measurement: Sendable {
    public static let warmup = 2.0
    public static let duration = 10.0
    public static let limit = warmup + duration
    public let request: Mode
    public private(set) var elapsed = 0.0
    public private(set) var end: End?
    public private(set) var frames = 0
    public private(set) var size: Size?
    public private(set) var sizeChanges = 0
    public private(set) var drops = 0
    public private(set) var discontinuities = 0
    public private(set) var invalid = 0
    public private(set) var gaps = 0
    public private(set) var intervals = 0
    private var previous: Double?
    private var mean = 0.0
    private var squared = 0.0
    private var longest = 0.0
    private var shortest = Double.infinity

    public init(_ request: Mode) { self.request = request }
    public var measured: Double { min(Self.duration, max(0, elapsed - Self.warmup)) }
    public var averageFPS: Double? { measured > 0 ? Double(frames) / measured : nil }
    public var minimumFPS: Double? { intervals > 0 ? 1 / longest : nil }
    public var meanMS: Double? { intervals > 0 ? mean * 1000 : nil }
    public var fastestMS: Double? { intervals > 0 ? shortest * 1000 : nil }
    public var slowestMS: Double? { intervals > 0 ? longest * 1000 : nil }
    public var jitterMS: Double? { intervals > 1 ? sqrt(max(0, squared / Double(intervals))) * 1000 : nil }

    public mutating func advance(to time: Double) {
        guard end == nil, time.isFinite, time >= elapsed else { return }
        elapsed = time
        if time >= Self.limit { end = .complete }
    }

    public mutating func finish(_ reason: End, at time: Double) {
        guard end == nil else { return }
        if time.isFinite { elapsed = max(time, elapsed) }
        end = reason
    }

    public mutating func accept(_ sample: Sample, at time: Double) {
        guard end == nil, time.isFinite, time >= elapsed else { return }
        advance(to: time)
        guard time >= Self.warmup, end == nil else { return }
        switch sample {
        case .invalid:
            invalid += 1
            previous = nil
        case .drop(let discontinuity):
            drops += 1
            if discontinuity {
                discontinuities += 1
                previous = nil
            }
        case .frame(let dimensions, let pts):
            guard dimensions.valid else {
                invalid += 1
                previous = nil
                return
            }
            if let size, size != dimensions { sizeChanges += 1 }
            size = dimensions
            frames += 1
            guard pts.isFinite else {
                invalid += 1
                previous = nil
                return
            }
            defer { previous = pts }
            guard let previous else { return }
            let delta = pts - previous
            guard delta.isFinite, delta > 0, delta <= Self.limit else {
                discontinuities += 1
                return
            }
            if delta * request.fps > 1.5 { gaps += 1 }
            longest = max(longest, delta)
            shortest = min(shortest, delta)
            intervals += 1
            let deviation = delta - mean
            mean += deviation / Double(intervals)
            squared += deviation * (delta - mean)
        }
    }
}
