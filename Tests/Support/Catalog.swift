import Foundation

/// The app's String Catalog. The tests run without the app's bundle, so `String(localized:)` gives the English source;
/// what a Japanese iPhone shows is looked up here by that source (Scripts/test.sh runs from the repository root).
enum Catalog {
    private static let strings: [String: Any] = {
        guard let data = FileManager.default.contents(atPath: "Sources/App/Localizable.xcstrings"),
              let catalog = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
        return catalog["strings"] as? [String: Any] ?? [:]
    }()

    static func japanese(_ english: String) -> String? {
        let entry = strings[english] as? [String: Any]
        let ja = (entry?["localizations"] as? [String: Any])?["ja"] as? [String: Any]
        return (ja?["stringUnit"] as? [String: Any])?["value"] as? String
    }
}
