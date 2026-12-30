import SwiftUI
import CameraKit
import PreflightCore

struct SourceControls: View {
    let run: RunController
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("External video", systemImage: "web.camera")
                    .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") {
                    Task { await run.refresh() }
                }
                .keyboardShortcut("r")
            }
            if run.scanning {
                ProgressView("Looking for cameras…").controlSize(.small)
            } else if run.cameras.isEmpty {
                Text("Connect a camera with a USB data cable, enable UVC streaming, then choose Refresh. If it’s missing, check Camera in System Settings → Privacy & Security.")
                    .foregroundStyle(.secondary)
            } else {
                Picker("Camera", selection: Binding(get: { run.selectedID }, set: { run.select($0) })) {
                    Text("Choose a camera").tag(nil as String?)
                    ForEach(run.cameras) { camera in Text(camera.name).tag(Optional(camera.id)) }
                }
                if let camera = run.selected {
                    DisclosureGroup("USB power · " + camera.power.label) {
                        Text(camera.power.explanation)
                            .font(.callout).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if camera.modes.isEmpty {
                        Text("No frame rates reported. Check USB streaming mode, reconnect and refresh.")
                    } else {
                        Picker("Request", selection: Binding(get: { run.mode }, set: { run.choose($0) })) {
                            if run.mode == nil { Text("Choose a mode").tag(nil as Mode?) }
                            ForEach(camera.modes, id: \.self) { mode in
                                Text(mode.description).tag(Optional(mode))
                            }
                        }
                        DisclosureGroup("Advertised sizes and frame rates", isExpanded: $expanded) {
                            VStack(alignment: .leading, spacing: 5) {
                                ForEach(camera.offers, id: \.self) { offer in Text(offer.description) }
                            }
                            .font(.callout.monospacedDigit())
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                        }
                    }
                }
            }
        }
        .disabled(run.busy || run.scanning)
        .onChange(of: run.busy) { _, busy in if busy { expanded = false } }
    }
}
