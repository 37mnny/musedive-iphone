#if !LAB_PAD
import SwiftUI

/// How to do a setup task by hand: shown under the round button and the keyboard, and for whatever MuseDive could
/// not set up itself.
struct ManualSteps: View {
    let task: SetupTask

    var body: some View {
        switch task {
        case .createShortcut:
            Text("In Shortcuts, open Library › Apps › \(AppName.display) (the Shortcuts button below goes there). Touch and hold the icon of the “\(Self.tileTitle)” tile, not its name, and choose “New Shortcut”. Or tap +, search for “Muse” and add “\(Self.intentTitle)”.")
        case .assignSingleTap:
            Text("Then in \(SystemPath.text(.singleTap)), choose that shortcut at the bottom of the list. Do not touch the AssistiveTouch switch itself.")
        case .keyboard:
            Text("In \(SystemPath.text(.appKeyboards)), turn on \(AppName.display), then “Allow Full Access” and allow it.")
        case .liveActivities:
            Text("Turn on \(SystemPath.text(.appLiveActivities)).")
        }
    }

    /// As the App Shortcut and the intent call themselves in the Shortcuts app (TalkIntent.swift).
    static var tileTitle: String { String(localized: "Talk") }
    static var intentTitle: String { String(localized: "Talk to Muse") }

    static func name(of task: SetupTask) -> LocalizedStringKey {
        switch task {
        case .createShortcut: "Make the talk shortcut"
        case .assignSingleTap: "Put it on Single-Tap"
        case .keyboard: "Turn on the \(AppName.display) keyboard"
        case .liveActivities: "Turn on Live Activities"
        }
    }
}
#endif
