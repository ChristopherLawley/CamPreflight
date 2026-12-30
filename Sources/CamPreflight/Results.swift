import SwiftUI
import PreflightCore

struct Results: View {
    let report: PreflightCore.Measurement
    let name: String

    private var running: Bool { report.end == nil }
    private var steady: Bool { report.sufficient && report.concerns.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(report.title, systemImage: running ? "waveform" : steady ? "checkmark.circle.fill" : "exclamationmark.triangle")
                .font(.title2.bold())
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(running ? Color.accentColor : steady ? Color.green : Color.primary)
                .accessibilityAddTraits(.isHeader)
            Text("\(name) · Requested \(report.request.description)")
                .foregroundStyle(.secondary)
            if running {
                ProgressView(value: min(report.elapsed, PreflightCore.Measurement.limit), total: PreflightCore.Measurement.limit)
                    .accessibilityLabel("Test progress")
            }
            HStack(alignment: .top, spacing: 24) {
                Metric(label: "Last delivered", value: report.size?.description ?? "—", prominent: true)
                Metric(label: "Average fps", value: number(report.averageFPS), prominent: true)
            }
            .padding(16)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12))
            Text(timing).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            if !running {
                ForEach(report.concerns, id: \.self) { Text($0) }
                if steady {
                    Text("Size and cadence matched within tolerance. This short check can’t verify power, audio or long sessions.")
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 12, alignment: .leading)],
                      alignment: .leading, spacing: 14) {
                ForEach(report.metrics, id: \.0) { metric in
                    Metric(label: metric.0, value: metric.1)
                }
            }
            DisclosureGroup("How to read these numbers") {
                Text("Average fps counts frames per measured second. Minimum fps uses the longest valid frame timestamp interval. Jitter is the standard deviation of those intervals. Long gaps exceed 1.5 target intervals. Reported drops and discontinuities can overlap. Full sample requires 10 seconds, 20 valid intervals and no invalid samples or timestamp resets.")
                    .foregroundStyle(.secondary).font(.callout).padding(.top, 6)
            }
        }
        .textSelection(.enabled)
        .accessibilityElement(children: .contain)
    }

    private var timing: String {
        let parts = "\(number(report.elapsed, digits: 1)) s elapsed · \(number(report.measured, digits: 1)) s measured"
        return running ? parts + " · 2 s warmup" : report.confidence + " · " + parts
    }
}

private struct Metric: View {
    let label: String
    let value: String
    var prominent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.callout).foregroundStyle(.secondary)
            Text(value).font(prominent ? .title.bold() : .headline).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
