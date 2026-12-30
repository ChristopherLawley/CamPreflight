import SwiftUI
import UniformTypeIdentifiers
import CameraKit
import PreflightCore

struct PreflightView: View {
    let run: RunController
    @State private var saving = false
    @State private var exportError = false
    @State private var document = SummaryDocument()
    @AccessibilityFocusState private var resultFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SourceControls(run: run)
                Divider()
                if run.previewing {
                    Label("Preview active in the menu bar", systemImage: "video.fill")
                } else if let report = run.result {
                    Results(report: report, name: run.testedName ?? "External camera")
                        .accessibilityFocused($resultFocused)
                } else if run.busy {
                    ProgressView(run.stopping ? "Stopping…" : "Checking access and starting video…")
                        .frame(maxWidth: .infinity, minHeight: 140)
                } else {
                    ContentUnavailableView {
                        Label("Check before filming", systemImage: "waveform.path.ecg")
                    } description: {
                        Text("Allow 2 seconds to warm up, then 10 seconds to measure delivery. The test stops automatically.")
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .frame(minWidth: 440, minHeight: 380)
        .task { await run.refresh() }
        .onChange(of: run.busy) { _, running in
            if !running { resultFocused = true }
        }
        .fileExporter(isPresented: $saving, document: document, contentType: .plainText,
                      defaultFilename: "CamPreflight") { result in
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError {
                exportError = true
            }
        }
        .alert("Couldn’t save the summary", isPresented: $exportError) {
            Button("OK", role: .cancel) {}
        } message: { Text("Choose a writable folder and try again. Your results are still here.") }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Video timing only. No recording, microphone or uploads.", systemImage: "lock")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                if run.busy {
                    Text(run.stopping ? "Stopping…" : run.previewing ? "Preview" : "Test in progress").foregroundStyle(.secondary)
                    Spacer()
                    Button(run.previewing ? "Stop Preview" : "Stop Test", role: .cancel) { run.cancel() }
                        .disabled(run.stopping)
                        .keyboardShortcut(.cancelAction)
                } else {
                    if let report = run.result, report.elapsed > 0 {
                        Button("Save Summary…") {
                            document = SummaryDocument(report.summary)
                            saving = true
                        }
                        .keyboardShortcut("s")
                        .help("Save metrics without the camera name or identifier.")
                    }
                    Spacer()
                    Button(run.result == nil ? "Start Test" : "Test Again") { run.start() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(run.mode == nil || run.scanning)
                        .help("Request camera access if needed, then run a 12-second check.")
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct SummaryDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String

    init(_ text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
