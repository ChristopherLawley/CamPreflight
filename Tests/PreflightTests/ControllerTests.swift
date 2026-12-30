import AVFoundation
import Foundation
import os
import Testing
import PreflightCore
@testable import CameraKit

private final class FakeStream: CameraKit.Stream, Sendable {
    private let callback = OSAllocatedUnfairLock<(@Sendable (PreflightCore.Measurement) -> Void)?>(initialState: nil)
    let stops = OSAllocatedUnfairLock(initialState: 0)
    var started: Bool { callback.withLock { $0 != nil } }
    @MainActor func makePreview() -> AVCaptureVideoPreviewLayer? {
        // No inputs, devices, permission calls or running sessions.
        AVCaptureVideoPreviewLayer(session: AVCaptureSession())
    }
    func start(_ send: @escaping @Sendable (PreflightCore.Measurement) -> Void) { callback.withLock { $0 = send } }
    func stop() { stops.withLock { $0 += 1 }; emit(.cancelled) }
    func emit(_ reason: End) {
        var value = PreflightCore.Measurement(Mode(Size(1920, 1080), fps: 30))
        value.finish(reason, at: reason == .complete ? 12 : 3)
        let action = callback.withLock { $0 }
        action?(value)
    }
}

private final class FakeProvider: Provider, Sendable {
    let attempts = OSAllocatedUnfairLock(initialState: 0)
    let sessions = OSAllocatedUnfairLock(initialState: [FakeStream]())
    let permission: @Sendable () async -> Bool
    init(_ permission: @escaping @Sendable () async -> Bool = { true }) { self.permission = permission }
    func cameras() async -> [Camera] {
        let offers = [Offer(Size(1920, 1080), 30, 30)].compactMap { $0 }
        return [Camera(id: "fixture-camera-id", name: "Synthetic Camera", offers: offers)]
    }
    func access() async -> Bool {
        attempts.withLock { $0 += 1 }
        return await permission()
    }
    func stream(id: String, mode: Mode) -> any CameraKit.Stream {
        let stream = FakeStream()
        sessions.withLock { $0.append(stream) }
        return stream
    }
    var last: FakeStream? { sessions.withLock { $0.last } }
}

@MainActor private func until(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(3))
    while !condition(), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
    try #require(condition())
}

@Test @MainActor func noImplicitAccess() async {
    let provider = FakeProvider()
    let run = RunController(provider)
    await run.refresh()
    run.start()
    run.select("missing")
    run.start(preview: true)
    run.select("fixture-camera-id")
    #expect(!run.busy && run.mode != nil)
    #expect(provider.attempts.withLock { $0 } == 0)
    #expect(provider.last == nil)
}

@Test @MainActor func permissionDenied() async throws {
    let provider = FakeProvider { false }
    let run = RunController(provider)
    await run.refresh()
    run.select("fixture-camera-id")
    run.start()
    try await until { !run.busy }
    #expect(run.result?.end == .denied && provider.last == nil)
}

@Test @MainActor func lateAccessAfterDismissal() async throws {
    let gate = AsyncStream<Bool>.makeStream()
    let provider = FakeProvider {
        for await allowed in gate.stream { return allowed }
        return false
    }
    let run = RunController(provider)
    await run.refresh()
    run.select("fixture-camera-id")
    run.start(preview: true)
    try await until { provider.attempts.withLock { $0 } == 1 }
    run.closePreview()
    gate.continuation.yield(true)
    gate.continuation.finish()
    await Task.yield()
    #expect(!run.busy && provider.last == nil && run.layer == nil)
}

@Test @MainActor func closeStopsPreviewOnce() async throws {
    let provider = FakeProvider()
    let run = RunController(provider)
    await run.refresh()
    run.select("fixture-camera-id")
    run.start(preview: true)
    try await until { provider.last?.started == true }
    #expect(run.layer != nil)
    run.closePreview()
    run.closePreview()
    try await until { !run.busy }
    #expect(provider.last?.stops.withLock { $0 } == 1)
    #expect(run.layer == nil && run.result == nil)
}

@Test @MainActor func disconnectRequiresExplicitRestart() async throws {
    let provider = FakeProvider()
    let run = RunController(provider)
    await run.refresh()
    run.select("fixture-camera-id")
    run.start()
    run.start()
    try await until { provider.last?.started == true }
    let first = try #require(provider.last)
    first.emit(.disconnected)
    try await until { !run.busy && !run.cameras.isEmpty }
    #expect(run.selected == nil && run.result?.end == .disconnected)
    run.start()
    #expect(provider.sessions.withLock { $0.count } == 1)
    run.select("fixture-camera-id")
    run.start()
    try await until { provider.last !== first && provider.last?.started == true }
    first.emit(.complete)
    run.closePreview()
    await Task.yield()
    #expect(run.busy && run.result == nil)
    run.cancel()
    try await until { !run.busy }
    let summary = try #require(run.result?.summary)
    #expect(!summary.contains("Synthetic Camera") && !summary.contains("fixture-camera-id"))
    #expect(run.result?.end == .cancelled)
}
