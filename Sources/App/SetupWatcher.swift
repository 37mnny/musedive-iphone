#if !LAB_PAD
import ActivityKit
import AVFAudio
import SwiftUI
import UserNotifications

@MainActor
final class SetupWatcher: ObservableObject {
    @Published private(set) var progress = SetupProgress()
    private let defaults = UserDefaults.standard

    func refresh() {
        var p = progress
        let api = UIAccessibility.isAssistiveTouchRunning
        let pointer = defaults.bool(forKey: SetupProgress.Key.pointerSeen)
        p.assistiveTouch = SetupProgress.assistiveTouchOn(api: api, pointerSeen: pointer)
        if p.assistiveTouch != progress.assistiveTouch {
            IntentTrace.note("assistiveTouch api=\(api ? 1 : 0) pointer=\(pointer ? 1 : 0)")
        }
        p.liveActivities = ActivityAuthorizationInfo().areActivitiesEnabled
        p.microphone = switch AVAudioApplication.shared.recordPermission {
        case .granted: .granted
        case .denied: .denied
        default: .unknown
        }
        p.roundButtonUsed = defaults.bool(forKey: SetupProgress.Key.roundButtonUsed)
        p.boardSeen = defaults.bool(forKey: SetupProgress.Key.boardSeen)
        p.keyboardSeen = defaults.bool(forKey: SetupProgress.Key.keyboardSeen)
        p.roundButtonAssigned = defaults.bool(forKey: SetupProgress.Key.roundButtonAssigned)
        p.keyboardEnabled = defaults.bool(forKey: SetupProgress.Key.keyboardEnabled)
        progress = p
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            progress.notifications = switch settings.authorizationStatus {
            case .notDetermined: .unknown
            case .denied: .denied
            default: .granted
            }
        }
    }

    func update(paired: Bool, hid: Bool, keyboard: Bool) {
        progress.musePaired = paired
        if hid {
            defaults.set(true, forKey: SetupProgress.Key.boardSeen)
            progress.boardSeen = true
        }
        if keyboard {
            defaults.set(true, forKey: SetupProgress.Key.keyboardSeen)
            progress.keyboardSeen = true
        }
    }

    func requestPermissions() {
        Task {
            _ = await VoiceRecorder.permitted()
            await FinishNotifier.shared.askIfNeeded()
            refresh()
        }
    }

    static func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }
}
#endif
