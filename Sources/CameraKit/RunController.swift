import Foundation
import AVFoundation
import Observation
import PreflightCore

public protocol Stream: AnyObject, Sendable {
    func start(_ send: @escaping @Sendable (PreflightCore.Measurement) -> Void)
    @MainActor func makePreview() -> AVCaptureVideoPreviewLayer?
    func stop()
}

public protocol Provider: Sendable {
    func cameras() async -> [Camera]
    func access() async -> Bool
    func stream(id: String, mode: Mode) -> any Stream
}

/// The only path from the Start button to a device. Identity tokens make stale
/// permission, discovery and session callbacks harmless across repeated runs.
@MainActor @Observable
public final class RunController {
    public private(set) var cameras: [Camera] = []
    public private(set) var selectedID: String?
    public private(set) var mode: Mode?
    public private(set) var result: PreflightCore.Measurement?
    public private(set) var testedName: String?
    public private(set) var busy = false
    public private(set) var scanning = false
    public private(set) var stopping = false
    public private(set) var previewing = false
    public private(set) var layer: AVCaptureVideoPreviewLayer?
    public private(set) var previewStatus: PreflightCore.Measurement?
    public var activityChanged: (@MainActor (Bool) -> Void)?
    private let provider: any Provider
    private var stream: (any Stream)?
    private var discovery: UUID?
    private var token: UUID?

    public init(_ provider: any Provider) { self.provider = provider }

    public var selected: Camera? { cameras.first { $0.id == selectedID } }

    public func refresh() async {
        guard !busy else { return }
        let id = UUID()
        discovery = id
        scanning = true
        let list = await provider.cameras()
        guard discovery == id else { return }
        scanning = false
        cameras = list
        if selected == nil {
            selectedID = nil
            mode = nil
        } else if let mode, selected?.modes.contains(mode) != true {
            self.mode = nil
        }
    }

    public func select(_ id: String?) {
        guard !busy else { return }
        selectedID = cameras.first { $0.id == id }?.id
        mode = selected?.suggested
    }

    public func choose(_ choice: Mode?) {
        guard !busy, let choice, selected?.modes.contains(choice) == true else { return }
        mode = choice
    }

    public func start(preview: Bool = false) {
        guard !busy, !scanning, let selected, let mode, selected.modes.contains(mode) else { return }
        let key = UUID()
        token = key
        busy = true
        previewing = preview
        previewStatus = nil
        activityChanged?(true)
        if !preview {
            testedName = selected.name
            result = nil
        }
        Task {
            guard token == key else { return }
            await authorize(key, selected: selected, mode: mode)
        }
    }

    private func authorize(_ key: UUID, selected: Camera, mode: Mode) async {
        let allowed = await provider.access()
        guard token == key else { return }
        guard allowed, !Task.isCancelled else {
            var failure = PreflightCore.Measurement(mode)
            failure.finish(allowed ? .cancelled : .denied, at: 0)
            receive(failure, for: key)
            return
        }
        let run = provider.stream(id: selected.id, mode: mode)
        if previewing {
            guard let preview = run.makePreview() else {
                var failed = PreflightCore.Measurement(mode)
                failed.finish(.failed, at: 0)
                receive(failed, for: key)
                return
            }
            layer = preview
        }
        stream = run
        run.start { [weak self] value in
            Task { @MainActor in self?.receive(value, for: key) }
        }
    }

    private func receive(_ next: PreflightCore.Measurement, for key: UUID) {
        let previous = previewing ? previewStatus : result
        guard token == key, next.elapsed >= (previous?.elapsed ?? 0) else { return }
        if previewing { previewStatus = next } else { result = next }
        guard next.end != nil else { return }
        layer?.session = nil
        layer = nil
        previewing = false
        activityChanged?(false)
        stream = nil
        busy = false
        token = nil
        stopping = false
        if next.end == .disconnected || next.end == .changed {
            select(nil)
            cameras = []
            Task { await refresh() }
        }
    }

    public func closePreview() {
        if previewing { cancel() }
    }

    public func cancel() {
        guard busy, !stopping else { return }
        if let stream {
            stopping = true
            layer?.isHidden = true
            stream.stop()
        } else if let mode, let token {
            var stopped = PreflightCore.Measurement(mode)
            stopped.finish(.cancelled, at: 0)
            receive(stopped, for: token)
        }
    }
}
