import Foundation

public struct Size: Hashable, Sendable, CustomStringConvertible {
    public let width: Int
    public let height: Int
    public init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
    }
    public var valid: Bool { (1...65536).contains(width) && (1...65536).contains(height) }
    public var description: String { "\(width) × \(height)" }
}

public func number(_ value: Double?, digits: Int = 2) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(.number.locale(Locale(identifier: "en_US_POSIX"))
        .grouping(.never).precision(.fractionLength(digits)))
}

public struct Mode: Hashable, Sendable, CustomStringConvertible {
    public let size: Size
    public let fps: Double
    public init(_ size: Size, fps: Double) {
        self.size = size
        self.fps = fps
    }
    public var description: String { "\(size) · \(number(fps)) fps" }
}

public struct Offer: Hashable, Sendable, CustomStringConvertible {
    public let size: Size
    public let low: Double
    public let high: Double

    public init?(_ size: Size, _ low: Double, _ high: Double) {
        guard size.valid, low.isFinite, high.isFinite, low > 0, low <= high, high <= 10000 else { return nil }
        self.size = size
        self.low = low
        self.high = high
    }

    public var description: String {
        let range = low == high ? number(low) : "\(number(low))–\(number(high))"
        return "\(size) · \(range) fps"
    }

    public var choices: [Mode] {
        let common: [Double] = [15, 24000.0/1001, 24, 25, 30000.0/1001, 30, 50, 60000.0/1001, 60, 120]
        var rates = [low]
        if high != low { rates.append(high) }
        for rate in common where low < rate && rate < high {
            if !rates.contains(where: { abs($0 - rate) < 0.005 }) { rates.append(rate) }
        }
        return rates.map { Mode(size, fps: $0) }
    }
}

public struct Camera: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let offers: [Offer]
    public let power: PowerEvidence
    public init(id: String, name: String, offers: [Offer], power: PowerEvidence = .absent) {
        self.power = power
        self.id = id
        self.name = name
        self.offers = Set(offers).sorted {
            ($0.size.width, $0.size.height, $0.high, $0.low) > ($1.size.width, $1.size.height, $1.high, $1.low)
        }
    }
    public var modes: [Mode] {
        Set(offers.flatMap(\.choices)).sorted {
            ($0.size.width, $0.size.height, $0.fps) > ($1.size.width, $1.size.height, $1.fps)
        }
    }
    public var suggested: Mode? {
        modes.first { $0.size == Size(1920, 1080) && abs($0.fps - 30) < 0.05 } ?? modes.first
    }
}
