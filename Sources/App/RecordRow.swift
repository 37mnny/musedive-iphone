#if !LAB_PAD
import SwiftUI

struct RecordRow: View {
    let record: PilotSession.Record

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: record.report.outcome == .verified ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(Theme.ink)
                Text(record.at.formatted(date: .omitted, time: .standard)).monospacedDigit()
                Text(record.source).foregroundStyle(Theme.ink2)
            }.font(.footnote)
            Text(PlanText.oneLine(record.plan)).font(.system(.caption2, design: .monospaced)).foregroundStyle(Theme.ink2)
            if let failed = record.report.failedStep {
                Text("Stopped at step \(failed + 1): \(record.report.reason.explanation)").font(.caption)
            } else if record.report.outcome == .blocked {
                Text("Not run: \(record.report.reason.explanation)").font(.caption)
            }
        }
    }
}
#endif
