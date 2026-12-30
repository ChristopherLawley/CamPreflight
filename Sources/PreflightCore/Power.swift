/// Evidence must be specific to this input. Production currently has only
/// AVFoundation transport. A port budget is never converted to camera draw.
public enum PowerEvidence: Equatable, Sendable {
    case absent, usbTransport, ambiguous, hub
    case matchedPortAvailable(mA: Int)
    case matchedDeviceDeclared(mA: Int)
    case reportedContract(mV: Int, mA: Int)

    public var label: String {
        switch self {
        case .matchedPortAvailable(let mA) where mA > 0: "Available · Port capacity \(mA) mA"
        case .matchedDeviceDeclared(let mA) where mA > 0: "Reported · Declared maximum \(mA) mA"
        case .reportedContract(let mV, let mA) where mV > 0 && mA > 0: "Reported · Contract \(mV) mV / \(mA) mA"
        default: "Unknown"
        }
    }

    public var explanation: String {
        let context: String
        switch self {
        case .usbTransport: context = "USB video transport reported. The power source is unverified."
        case .ambiguous: context = "No unique match to a USB port."
        case .hub: context = "A hub may supply power independently."
        case .absent: context = "No power data for this input."
        default: context = "Port limits, device declarations and contracts describe different constraints."
        }
        return context + " Actual draw and battery charging are unknown. Check the camera or an inline USB-C meter."
    }
}
