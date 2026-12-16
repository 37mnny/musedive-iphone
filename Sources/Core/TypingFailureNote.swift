import Foundation

/// The diagnosis of a failed phone.type, put on its error message. Muse passes a failed command's message on to the
/// conversation but, on the test device, not its payload, so the reason codes would otherwise never reach whoever reads
/// the reply. Only reason codes, counts, ratios and the executor's trace (stage names, counts, positions) go in.
enum TypingFailureNote {
    /// Characters the note may add, brackets included: a reply stays readable when it is spoken or shown on a gadget.
    static let maxNote = 600

    private static let keys = ["stage", "open_reason", "failed_step", "returned_to_app", "return_basis", "fallback_from",
                               "cycles", "used_globe_menu", "claimed", "acked", "inserted", "allowed_paste",
                               "verify_looks", "verify_rows", "verify_counts", "verify_prior",
                               "verify_distance", "verify_needle_len"]

    private static let returnKeys = ["return_strokes", "return_looks", "return_state", "return_check",
                                     "return_band", "return_anchors", "return_keys"]

    /// A copy already in the rows the check compares keeps the count from rising whether or not this paste added
    /// another, so Muse is told to look for a duplicate rather than paste again.
    static func pasteUnconfirmed(copiesBefore: Int) -> String {
        copiesBefore > 0
            ? "Paste unconfirmed: the same text was already on screen before this paste. Check the field for a duplicate before retrying."
            : "Paste unconfirmed. Check the field before retrying."
    }

    static func message(_ base: String, _ payload: [String: Any]) -> String {
        let stage = payload["stage"] as? String
        let fields = stage == "return" || stage == "foreground" ? keys + returnKeys : keys
        let codes = fields.compactMap { key in payload[key].map { "\(key)=\(text(of: $0))" } }
        // Once Adv Pilot came up, the open step's last line (Spotlight's Return) reads like a verdict on the swipe back.
        let trace = stage == "foreground" ? (payload["open_trace"] as? [String] ?? []) : []
        // The rows line says why no result passed for the app; without one, the last stage reached.
        let line = trace.last { $0.contains("open: rows") || $0.contains("search closed") } ?? trace.last
        var note = codes.joined(separator: " ")
        if let line { note += (note.isEmpty ? "" : " | ") + line }
        guard !note.isEmpty else { return base }
        if note.count > maxNote - 3 { note = String(note.prefix(maxNote - 4)) + "…" }
        return base + " [" + note + "]"
    }

    private static let methods: Set<String> = ["auto", "hid", "romaji", "keyboard_ext", "clipboard_hop", "paste"]
    private static let outcomeKeys = ["method", "fallback_from", "committed", "return_basis", "return_band",
                                      "return_keys", "allowed_paste", "verify_counts", "verify_prior", "length"]

    /// One trace line for every phone.type, success included: an earlier success explains a copy already on screen.
    static func traceLine(params: [String: Any], result: [String: Any]) -> String {
        let asked = (params["method"] as? String ?? "auto").lowercased()
        var parts = ["phone.type end ok=\(result["ok"] as? Bool == true)", "asked=\(methods.contains(asked) ? asked : "other")",
                     "clear=\(params["clear"] as? Bool == true)", "enter=\(params["enter"] as? Bool == true)"]
        let payload = result["payload"] as? [String: Any] ?? [:]
        parts += outcomeKeys.compactMap { key in payload[key].map { "\(key)=\(text(of: $0))" } }
        return parts.joined(separator: " ")
    }

    private static func text(of value: Any) -> String {
        if value is NSNull { return "null" }
        if let flag = value as? Bool { return flag ? "true" : "false" }
        return "\(value)"
    }
}
