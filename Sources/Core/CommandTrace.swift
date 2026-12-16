import Foundation

/// Trace lines for Muse commands that did not run or failed. Muse acts on our error text (it may open the app or try
/// again), so the line keeps which command it was and the first words of our own English message. Anything after
/// the first sign or non-ASCII letter (positions, app names, screen words, state) stays out.
enum CommandTrace {
    static func failure(command: String, result: [String: Any]) -> String {
        "cmd \(name(command)) failed why=\(why(result["error"] as? String))"
    }

    static func refused(command: String, why: String) -> String {
        "cmd \(name(command)) refused why=\(why)"
    }

    private static func name(_ command: String) -> String {
        let kept = command.lowercased().filter { $0.isASCII && ($0.isLetter || $0 == "." || $0 == "_") }
        return kept.isEmpty ? "other" : String(kept.prefix(32))
    }

    private static func why(_ error: String?) -> String {
        guard let error else { return "none" }
        let head = error.prefix { $0.isASCII && ($0.isLetter || $0 == " ") }
        let words = head.lowercased().split(separator: " ").prefix(5)
        return words.isEmpty ? "other" : words.joined(separator: "_")
    }
}
