import AVFoundation
import PreflightCore

public struct ExternalCameras: Provider {
    public init() {}

    static func devices() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: .video, position: .unspecified)
            .devices.filter { $0.isConnected && !$0.hasMediaType(.audio) && !$0.hasMediaType(.muxed) }
    }

    static func offer(_ format: AVCaptureDevice.Format, _ range: AVFrameRateRange) -> Offer? {
        let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        guard range.minFrameDuration.isNumeric, range.minFrameDuration.seconds > 0,
              range.maxFrameDuration.isNumeric, range.maxFrameDuration.seconds > 0 else { return nil }
        return Offer(Size(Int(size.width), Int(size.height)), range.minFrameRate, range.maxFrameRate)
    }

    public func cameras() async -> [Camera] {
        let devices = Self.devices()
        return devices.enumerated().map { index, device in
            let offers = device.formats.flatMap { format in
                format.videoSupportedFrameRateRanges.compactMap { Self.offer(format, $0) }
            }
            let duplicate = devices.filter { $0.localizedName == device.localizedName }.count > 1
            let suffix = duplicate ? " · Input \(index + 1)" : ""
            // kIOAudioDeviceTransportTypeUSB ('usb ') in IOKit/audio/IOAudioTypes.h
            let transport: PowerEvidence = device.transportType == 0x75736220 ? .usbTransport : .absent
            return Camera(id: device.uniqueID, name: device.localizedName + suffix, offers: offers, power: transport)
        }
    }

    public func access() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    public func stream(id: String, mode: Mode) -> any Stream { VideoStream(id: id, mode: mode) }

    static func configure(_ device: AVCaptureDevice, for mode: Mode) throws {
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        guard device.isConnected else { throw End.disconnected }
        if #available(macOS 26, *), device.isVideoFrameDurationLocked || device.isFollowingExternalSyncDevice {
            throw End.changed
        }
        for format in device.formats {
            for range in format.videoSupportedFrameRateRanges {
                guard let offer = offer(format, range), offer.choices.contains(mode) else { continue }
                let interval: CMTime
                if mode.fps == offer.high {
                    interval = range.minFrameDuration
                } else if mode.fps == offer.low {
                    interval = range.maxFrameDuration
                } else {
                    interval = CMTime(seconds: 1 / mode.fps, preferredTimescale: 120_000_000)
                }
                guard interval >= range.minFrameDuration, interval <= range.maxFrameDuration else { continue }
                device.activeFormat = format
                if #available(macOS 15, *), device.isAutoVideoFrameRateEnabled { throw End.changed }
                device.activeVideoMinFrameDuration = interval
                device.activeVideoMaxFrameDuration = interval
                return
            }
        }
        throw End.changed
    }
}
