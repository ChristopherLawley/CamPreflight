import Testing
import PreflightCore

private let hd = Size(1920, 1080)
private let mode = Mode(hd, fps: 30)

private func sample(rate: Double = 30, count: Int = 300, size: Size = hd) -> PreflightCore.Measurement {
    var run = PreflightCore.Measurement(mode)
    for i in 0..<count {
        let time = Double(i) / rate
        run.accept(.frame(size, pts: time), at: time + 2)
    }
    run.advance(to: 12)
    return run
}

@Test func steady() throws {
    let run = sample()
    #expect(run.frames == 300)
    #expect(run.intervals == 299)
    #expect(run.averageFPS == 30)
    let minimumFPS = try #require(run.minimumFPS)
    #expect(abs(minimumFPS - 30) < 0.001)
    let meanMS = try #require(run.meanMS)
    #expect(abs(meanMS - 1000.0 / 30) < 0.001)
    let jitterMS = try #require(run.jitterMS)
    #expect(jitterMS < 0.001)
    #expect(run.sufficient && run.concerns.isEmpty)
}

@Test func excludesWarmupAndDeadline() {
    var run = PreflightCore.Measurement(mode)
    run.accept(.drop(discontinuity: true), at: 1)
    run.accept(.frame(Size(5, 5), pts: 0), at: 1.999)
    run.accept(.frame(hd, pts: 1), at: 2)
    run.accept(.frame(hd, pts: 11), at: 12)
    #expect(run.frames == 1 && run.intervals == 0)
    #expect(run.drops == 0 && run.sizeChanges == 0)
    #expect(run.measured == 10 && !run.sufficient)
}

@Test func silenceIsNeverSteady() {
    let run = sample(count: 0)
    #expect(run.title == "No frames received")
    #expect(run.minimumFPS == nil && run.averageFPS == 0)
}

@Test func stalledDeliveryCountsSilentTail() {
    let run = sample(count: 150)
    #expect(run.averageFPS == 15)
    #expect(!run.concerns.isEmpty)
}

@Test func differentModeAndCadence() {
    let run = sample(rate: 24, count: 240, size: Size(1280, 720))
    #expect(run.size == Size(1280, 720))
    #expect(run.concerns.count >= 2)
    #expect(run.averageFPS == 24)
}

@Test func dropAndGapAreIndependent() throws {
    var run = PreflightCore.Measurement(mode)
    run.accept(.frame(hd, pts: 0), at: 2)
    run.accept(.frame(hd, pts: 0.03), at: 2.03)
    run.accept(.drop(discontinuity: false), at: 2.06)
    run.accept(.frame(hd, pts: 0.10), at: 2.10)
    #expect(run.drops == 1 && run.gaps == 1)
    let jitterMS = try #require(run.jitterMS)
    #expect(abs(jitterMS - 20) < 0.001)
    let slowestMS = try #require(run.slowestMS)
    #expect(abs(slowestMS - 70) < 0.001)
    let fastestMS = try #require(run.fastestMS)
    #expect(abs(fastestMS - 30) < 0.001)
}

@Test func invalidAndClockReset() {
    var run = PreflightCore.Measurement(mode)
    run.accept(.frame(hd, pts: 5), at: 2)
    run.accept(.frame(hd, pts: 5), at: 3)
    run.accept(.frame(hd, pts: -1), at: 4)
    run.accept(.drop(discontinuity: true), at: 5)
    run.accept(.frame(hd, pts: 10), at: 6)
    run.accept(.frame(hd, pts: .nan), at: 7)
    run.accept(.frame(Size(0, 0), pts: 11), at: 8)
    run.accept(.invalid, at: 9)
    run.accept(.frame(hd, pts: 12), at: .infinity)
    run.accept(.frame(hd, pts: 13), at: 3)
    #expect(run.invalid == 3 && run.discontinuities == 3)
    #expect(run.intervals == 0 && run.frames == 5)
    #expect(!run.summary.contains("nan"))
}

@Test func partialAndLateCallbacks() {
    var run = PreflightCore.Measurement(mode)
    run.accept(.frame(hd, pts: 1), at: 2.3)
    run.accept(.frame(Size(1280, 720), pts: 2), at: 3)
    run.finish(.disconnected, at: 4)
    run.finish(.complete, at: 12)
    run.accept(.frame(hd, pts: 3), at: 5)
    #expect(run.end == .disconnected && run.measured == 2)
    #expect(run.sizeChanges == 1 && run.frames == 2)
    #expect(!run.sufficient)
}

@Test func excludesIdentityAndRawTime() {
    let output = sample().summary
    #expect(output.contains("1920 × 1080"))
    #expect(output.contains("Average fps  30.00"))
    #expect(!output.contains("uniqueID") && !output.contains("/Users/"))
}

@Test func ratesRespectRanges() throws {
    let offer = try #require(Offer(hd, 23, 60))
    let camera = Camera(id: "fixture", name: "Synthetic", offers: [offer, offer])
    #expect(camera.offers.count == 1)
    #expect(camera.modes.contains(mode))
    #expect(camera.modes.contains(Mode(hd, fps: 30000.0 / 1001)))
    #expect(camera.modes.allSatisfy { $0.fps >= 23 && $0.fps <= 60 })
    #expect(camera.suggested == mode)
}

@Test func rejectsBrokenRanges() {
    #expect(Offer(hd, 0, 30) == nil)
    #expect(Offer(hd, 30, .nan) == nil)
    #expect(Offer(hd, 30, 15) == nil)
    #expect(Offer(Size(-1, 5), 30, 30) == nil)
}

@Test func powerAmbiguity() {
    for evidence in [PowerEvidence.absent, .usbTransport, .ambiguous, .hub, .matchedPortAvailable(mA: -1)] {
        #expect(evidence.label == "Unknown")
        #expect(evidence.explanation.contains("charging are unknown"))
    }
}

@Test func powerMetadataIsQualified() {
    #expect(PowerEvidence.matchedPortAvailable(mA: 1500).label == "Available · Port capacity 1500 mA")
    #expect(PowerEvidence.matchedDeviceDeclared(mA: 500).label == "Reported · Declared maximum 500 mA")
    let contract = PowerEvidence.reportedContract(mV: 5000, mA: 1500)
    #expect(contract.label.hasPrefix("Reported · Contract"))
    #expect(contract.explanation.contains("Actual draw and battery charging are unknown"))
}
