import Foundation

extension Measurement {
    public var sufficient: Bool {
        end == .complete && measured >= Self.duration && intervals >= 20 && invalid == 0 && discontinuities == 0
    }

    public var concerns: [String] {
        var notes: [String] = []
        switch end {
        case .disconnected: notes.append("Camera disconnected. Reconnect, refresh and choose the camera again.")
        case .interrupted: notes.append("Capture interrupted. Close other camera apps and start a new test.")
        case .cancelled: notes.append("Stopped early. Start again for a full sample.")
        case .failed: notes.append("Couldn’t read the stream. Check the data cable and try a lower mode.")
        case .busy: notes.append("Camera in use. Quit other video apps and try again.")
        case .changed: notes.append("Mode unavailable. Refresh the list and choose a supported mode.")
        case .denied: notes.append("Camera access unavailable. Check System Settings → Privacy & Security → Camera.")
        default: break
        }
        if frames == 0 && end == .complete {
            notes.append("No frames arrived after warmup. Check USB streaming mode, power and the data cable.")
        } else if frames > 0 {
            if size != request.size || sizeChanges > 0 {
                notes.append("The delivered size differed or changed. Check the camera’s streaming size and reconnect.")
            }
            if let averageFPS, measured >= 1, abs(averageFPS - request.fps) > max(0.2, request.fps * 0.03) {
                notes.append("Delivery missed the requested rate. Try a direct USB port or lower frame rate.")
            }
            if let meanMS, abs(meanMS * request.fps / 1000 - 1) > 0.03 {
                notes.append("Frame timestamps differ from the target cadence. Check the camera’s frame rate setting.")
            }
            if let jitterMS, jitterMS * request.fps > 100 {
                notes.append("Timing varied by over 10% of a frame. Reduce system load and repeat.")
            }
        }
        if drops + gaps + discontinuities + invalid > 0 {
            notes.append("Timing or sample issues detected. Check the cable, bypass hubs and test again.")
        }
        if end == .complete && frames > 0 && intervals < 20 {
            notes.append("Too few valid intervals for a confident reading. Repeat at a higher rate.")
        }
        return notes
    }

    public var title: String {
        switch end {
        case .none: return elapsed < Self.warmup ? "Warming up" : "Measuring frames"
        case .complete:
            if frames == 0 { return "No frames received" }
            return sufficient && concerns.isEmpty ? "Stream looks steady" : "Review the stream"
        case .cancelled: return "Test stopped"
        case .disconnected: return "Camera disconnected"
        case .denied: return "Camera access needed"
        default: return "Test interrupted"
        }
    }

    public var confidence: String { sufficient ? "Full sample" : "Limited sample" }

    public var metrics: [(String, String)] {
        [
            ("Frames", String(frames)),
            ("Minimum fps", number(minimumFPS)),
            ("Mean interval", number(meanMS) + " ms"),
            ("Jitter (σ)", number(jitterMS) + " ms"),
            ("Shortest interval", number(fastestMS) + " ms"),
            ("Longest interval", number(slowestMS) + " ms"),
            ("Reported drops", String(drops)),
            ("Long gaps", String(gaps)),
            ("Discontinuities", String(discontinuities)),
            ("Size changes", String(sizeChanges)),
            ("Invalid samples", String(invalid)),
            ("Disconnects", end == .disconnected ? "1" : "0")
        ]
    }

    // Deliberately cannot take a camera, device name, raw notification or error.
    public var summary: String {
        ([
            "CamPreflight · \(title)",
            "Outcome  \(end?.rawValue ?? "running") · \(confidence)",
            "Requested  \(request)",
            "Last delivered  \(size?.description ?? "—")",
            "Average fps  \(number(averageFPS))",
            "Elapsed  \(number(elapsed)) s · warmup \(number(min(elapsed, Self.warmup))) s · measured \(number(measured)) s"
        ] + metrics.map { "\($0.0)  \($0.1)" } + concerns + [
            "Average uses wall time. Minimum is the reciprocal of the longest valid presentation interval.",
            "Jitter is population standard deviation. Gaps exceed 1.5 target intervals. Counts may overlap.",
            "Short video sample only. No audio, image quality, power or long-run assessment."
        ]).joined(separator: "\n") + "\n"
    }
}
