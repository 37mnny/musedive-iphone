import Foundation

enum MuseActivity {
    static func verb(for command: String) -> String? {
        switch command {
        case "phone.screen", "camera.capture": String(localized: "Checking the screen")
        case "phone.tap": String(localized: "Tap")
        case "phone.type": String(localized: "Typing")
        case "phone.swipe": String(localized: "Swipe")
        case "phone.open": String(localized: "Opening an app")
        case "phone.key": String(localized: "Key press")
        case "phone.home": String(localized: "To the Home Screen")
        case "phone.back": String(localized: "Back one screen")
        case "phone.run": String(localized: "Running steps")
        default: command.hasPrefix("phone.") ? String(localized: "Operating") : nil
        }
    }
}
