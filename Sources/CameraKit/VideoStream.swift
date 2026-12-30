import os
import AVFoundation
import Foundation
import PreflightCore

/// The delegate never retains or forwards a sample buffer. Native compressed
/// samples may only have a format description, with no pixel buffer attached.
enum Metadata {
    static func read(_ sample: CMSampleBuffer) -> Sample {
        guard CMSampleBufferIsValid(sample), CMSampleBufferDataIsReady(sample),
              CMSampleBufferGetNumSamples(sample) == 1,
              let format = CMSampleBufferGetFormatDescription(sample),
              CMFormatDescriptionGetMediaType(format) == kCMMediaType_Video else { return .invalid }
        let size: Size
        if let image = CMSampleBufferGetImageBuffer(sample) {
            size = Size(CVPixelBufferGetWidth(image), CVPixelBufferGetHeight(image))
        } else {
            guard CMSampleBufferGetTotalSampleSize(sample) > 0 else { return .invalid }
            let dimensions = CMVideoFormatDescriptionGetDimensions(format)
            size = Size(Int(dimensions.width), Int(dimensions.height))
        }
        return .frame(size, pts: CMSampleBufferGetPresentationTimeStamp(sample).seconds)
    }

    static func drop(_ sample: CMSampleBuffer) -> Sample {
        let reason = CMGetAttachment(sample, key: kCMSampleBufferAttachmentKey_DroppedFrameReason,
                                     attachmentModeOut: nil)
        let reset = reason.map { CFEqual($0, kCMSampleBufferDroppedFrameReason_Discontinuity) } ?? false
        return .drop(discontinuity: reset)
    }
}

/// Single-use driver. Session, timer, callbacks and all mutable state except
/// cancellation are confined to queue. A separate flag covers blocked startup.
final class VideoStream: NSObject, Stream, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "CamPreflight.stream", qos: .userInitiated)
    private let cancelled = OSAllocatedUnfairLock(initialState: false)
    private let id: String
    private let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private var device: AVCaptureDevice?
    private var observers: [NSObjectProtocol] = []
    private var timer: DispatchSourceTimer?
    private var report: PreflightCore.Measurement
    private var send: (@Sendable (PreflightCore.Measurement) -> Void)?
    private var origin: ContinuousClock.Instant?

    init(id: String, mode: Mode) {
        self.id = id
        report = PreflightCore.Measurement(mode)
    }

    private var elapsed: Double {
        guard let origin else { return 0 }
        let parts = origin.duration(to: .now).components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    // Attach once, before the session queue starts. Detach only after teardown.
    @MainActor func makePreview() -> AVCaptureVideoPreviewLayer? {
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspect
        return layer
    }

    func start(_ send: @escaping @Sendable (PreflightCore.Measurement) -> Void) {
        queue.async { [self] in
            guard self.send == nil, report.end == nil else { return }
            self.send = send
            do { try begin() }
            catch let reason as End { finish(reason) }
            catch { finish(.failed) }
        }
    }

    func stop() {
        cancelled.withLock { $0 = true }
        queue.async { [self] in finish(.cancelled) }
    }

    private func checkCancellation() throws {
        if cancelled.withLock({ $0 }) { throw End.cancelled }
    }

    private func begin() throws {
        try checkCancellation()
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { throw End.denied }
        guard let camera = ExternalCameras.devices().first(where: { $0.uniqueID == id }) else {
            throw End.disconnected
        }
        device = camera
        guard !camera.isInUseByAnotherApplication else { throw End.busy }
        observe(AVCaptureDevice.wasDisconnectedNotification, camera, .disconnected)
        observe(AVCaptureSession.runtimeErrorNotification, session, .failed)
        observe(AVCaptureSession.wasInterruptedNotification, session, .interrupted)
        try configure(camera)
        try checkCancellation()
        guard camera.isConnected else { throw End.disconnected }
        session.startRunning()
        try checkCancellation()
        guard session.isRunning else { throw End.failed }
        origin = .now
        let ticker = DispatchSource.makeTimerSource(queue: queue)
        ticker.schedule(deadline: .now(), repeating: .milliseconds(200), leeway: .milliseconds(10))
        ticker.setEventHandler { [weak self] in self?.tick() }
        timer = ticker
        ticker.resume()
    }

    private func configure(_ camera: AVCaptureDevice) throws {
        let input = try AVCaptureDeviceInput(device: camera)
        guard input.ports.contains(where: { $0.mediaType == .video }),
              !input.ports.contains(where: { $0.mediaType == .audio || $0.mediaType == .muxed }) else {
            throw End.changed
        }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        guard session.canAddInput(input) else { throw End.busy }
        session.addInput(input)
        guard session.canAddOutput(output) else { throw End.failed }
        session.addOutput(output)
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [:]
        output.setSampleBufferDelegate(self, queue: queue)
        try ExternalCameras.configure(camera, for: report.request)
    }

    private func observe(_ name: Notification.Name, _ object: AnyObject, _ reason: End) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) {
            [weak self] _ in self?.queue.async { [weak self] in self?.finish(reason) }
        })
    }

    private func tick() {
        guard send != nil else { return }
        guard device?.isConnected == true else { finish(.disconnected); return }
        guard session.isRunning else { finish(.interrupted); return }
        let time = elapsed
        if time >= PreflightCore.Measurement.limit { finish(.complete); return }
        report.advance(to: time)
        send?(report)
    }

    private func finish(_ reason: End) {
        guard let deliver = send else { return }
        send = nil
        let outcome: End = device?.isConnected == false ? .disconnected : reason
        report.finish(outcome, at: elapsed)
        timer?.cancel()
        timer = nil
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
        output.setSampleBufferDelegate(nil, queue: nil)
        session.stopRunning()
        for output in session.outputs { session.removeOutput(output) }
        for input in session.inputs { session.removeInput(input) }
        device = nil
        deliver(report)
    }

    private func handle(_ sample: Sample) {
        guard send != nil, origin != nil else { return }
        let time = elapsed
        if time >= PreflightCore.Measurement.limit {
            // Teardown outside the delegate callback.
            queue.async { [weak self] in self?.finish(.complete) }
            return
        }
        report.accept(sample, at: time)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        handle(Metadata.read(sampleBuffer))
    }

    func captureOutput(_ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        handle(Metadata.drop(sampleBuffer))
    }
}
