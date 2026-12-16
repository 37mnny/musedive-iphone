import Foundation

struct CommandTiming {
    var queue = 0.0
    /// The app's own wait before the command (the result toast or banner), so that it is not read as Muse's.
    var cue: Double?
    var pointer, settle, ocr, jpeg, upload: Double?
    var rounds: Int?
    var grids: [(before: Double, after: Double)] = []
    var ocrCached = false
    var settled, changed: Bool?

    func line(command: String, start: Double, end: Double, previous: Double?) -> String {
        let names = ["phone.tap", "phone.type", "phone.key", "phone.swipe", "phone.home",
                     "phone.open", "phone.back", "phone.screen", "phone.run", "camera.capture"]
        var fields = ["cmd", names.contains(command) ? command : "other"]
        func milliseconds(_ key: String, _ seconds: Double?) {
            if let seconds { fields.append("\(key)=\(Int((seconds * 1000).rounded()))") }
        }
        milliseconds("ms", end - start)
        milliseconds("queue", queue)
        milliseconds("cue", cue)
        // Longer gaps likely cross sessions. Keep this window positive and within a single conversation.
        if let previous, (0...120).contains(start - previous) { milliseconds("gap", start - previous) }
        milliseconds("pointer", pointer)
        if let rounds { fields.append("rounds=\(rounds)") }
        for (i, grid) in grids.enumerated() {
            milliseconds("before\(i + 1)", grid.before)
            milliseconds("after\(i + 1)", grid.after)
        }
        milliseconds("settle", settle)
        milliseconds("ocr", ocr)
        if ocrCached { fields.append("ocr_cached=1") }
        milliseconds("jpeg", jpeg)
        milliseconds("upload", upload)
        if let settled { fields.append("settled=\(settled ? 1 : 0)") }
        if let changed { fields.append("changed=\(changed ? 1 : 0)") }
        return fields.joined(separator: " ")
    }
}
