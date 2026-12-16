import Foundation

enum AppName {
    /// Equal to CFBundleDisplayName of the app, the keyboard and the widget (Scripts/check-project.py checks it). The
    /// Home Screen cuts names after about 12 characters, and clipboard_hop types this one into Spotlight.
    static let display = "MuseDive"
    /// The product's whole name, for headings and documents.
    static let full = "MuseDive for iPhone"
    /// clipboard_hop types the first one into Spotlight; the others are how OCR may read the same Top Hit card.
    static let spotlightNames = [display, "Muse Dive", "Adv Pilot"]
}
