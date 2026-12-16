import CoreGraphics

/// The menu the globe key opens, listing the keyboards to switch to.
enum KeyboardMenu {
    /// Notification banners carry the app's name near the top (about 0.06); the menu opens from the globe key at the
    /// bottom (0.945). 0.3 keeps every banner out on the test device.
    static let minMidY = 0.3

    /// Where the row of this app's keyboard is, in top-left normalized coordinates. When the name is on screen more
    /// than once (the note being written may hold it too), the lowest line is the menu's.
    static func entry(in lines: [(text: String, rect: CGRect)]) -> CGRect? {
        let name = squeezed(AppName.display)
        return lines.filter { $0.rect.midY > minMidY && squeezed($0.text).contains(name) }
            .max { $0.rect.midY < $1.rect.midY }?.rect
    }

    private static func squeezed(_ text: String) -> String {
        ScreenText.fold(text).filter { !$0.isWhitespace }
    }
}
