import SwiftUI
import CameraKit
import AVFoundation
import PreflightCore

struct QuickLookView: View {
    let run: RunController
    let diagnostics: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("CamPreflight").font(.headline)
                Spacer()
                if run.busy {
                    Label(status, systemImage: "video.fill").font(.callout.bold())
                }
            }
            if run.cameras.isEmpty {
                Text(run.scanning ? "Looking for cameras…" : "Connect a USB camera and enable streaming.")
                    .foregroundStyle(.secondary)
            } else {
                Picker("Camera", selection: Binding(get: { run.selectedID }, set: { run.select($0) })) {
                    Text("Choose a camera").tag(nil as String?)
                    ForEach(run.cameras) { Text($0.name).tag(Optional($0.id)) }
                }
                .disabled(run.busy || run.scanning)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(.black)
                if let layer = run.layer, !run.stopping {
                    PreviewSurface(preview: layer)
                        .accessibilityLabel("Live preview of " + (run.selected?.name ?? "camera"))
                } else {
                    Label(run.busy ? status : "Preview off", systemImage: "video.slash")
                        .foregroundStyle(.white)
                }
            }
            .frame(height: 180).clipShape(RoundedRectangle(cornerRadius: 10))
            if !run.busy, let last = run.previewStatus, last.end != .cancelled,
               let issue = last.concerns.first {
                Text(issue).font(.callout)
            } else if let mode = run.mode {
                Text("Request \(mode.description) · 12 s maximum").font(.callout)
            }
            if run.busy {
                Button(run.previewing ? "Stop Preview" : "Stop Test") { run.cancel() }
                    .disabled(run.stopping).keyboardShortcut(.cancelAction)
            } else {
                Button("Start Preview", systemImage: "play.fill") { run.start(preview: true) }
                    .disabled(run.mode == nil || run.scanning)
                    .keyboardShortcut(.return, modifiers: .command).buttonStyle(.borderedProminent)
            }
            Text("Closing the preview stops it. No audio or recording.")
                .font(.caption).foregroundStyle(.secondary)
            Divider()
            HStack {
                Button("Open Diagnostics…", action: diagnostics).keyboardShortcut("d")
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }
        .padding(16).frame(width: 356)
    }

    private var status: String {
        if run.stopping { return "Stopping…" }
        if !run.previewing { return "Diagnostics active" }
        return run.previewStatus == nil ? "Starting…" : "Live preview"
    }
}

private struct PreviewSurface: NSViewRepresentable {
    let preview: AVCaptureVideoPreviewLayer
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.layer = preview
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        if view.layer !== preview { view.layer = preview }
    }
}
