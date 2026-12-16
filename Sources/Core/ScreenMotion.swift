import Foundation

/// Tells a change of the page from a blinking text caret. While a field has the keyboard, the caret fades in and out
/// for as long as it stays there, so the screen never stops sending frames and a wait for a still screen runs to its cap.
enum ScreenMotion {
    /// A caret is 2–3 pt wide; blurred over a cell edge it covers up to 3 of the 96 columns.
    static let caretColumns = 3
    /// Rows of the tallest caret, at the largest accessibility text size (about 70 pt).
    static let caretRows = 18

    /// Whether the changed cells fit in a caret's strip. An empty change is not one.
    static func isCaret(_ area: ScreenRules.ChangedArea) -> Bool {
        area.cells > 0 && area.columns <= caretColumns && area.rows <= caretRows
    }

    /// Whether the page moved between two pictures, leaving out the status bar, the home bar, the scroll bar and a caret.
    /// Pictures that cannot be compared count as motion.
    static func moved(_ a: ProbeLogic.Grid, _ b: ProbeLogic.Grid) -> Bool {
        guard let area = pageChange(a, b) else { return true }
        return area.cells > 0 && !isCaret(area)
    }

    /// The changed cells of the page, without the status bar, the home bar and the scroll bar; nil when the pictures
    /// cannot be compared.
    static func pageChange(_ a: ProbeLogic.Grid, _ b: ProbeLogic.Grid) -> ScreenRules.ChangedArea? {
        let top = ScreenRules.contentRows.lowerBound + ScreenRules.rowMargin
        let bottom = ScreenRules.contentRows.upperBound - ScreenRules.rowMargin
        return ScreenRules.changedArea(a, b, around: CGRect(x: 0, y: top, width: 1, height: bottom - top), except: [])
    }
}

/// Follows the frames of the screen and keeps the time of the last one that moved the page.
struct MotionTracker: Sendable {
    /// The picture the next frames are compared with: the last one that moved. A fade in steps too small to count on
    /// their own still adds up against it.
    private var reference: ProbeLogic.Grid?
    private(set) var lastChange = 0.0
    /// A caret-shaped change went away again: a caret blinks on the page. A change of the same shape that stays (a
    /// digit, a deleted letter) does not go away.
    private(set) var caretBlinks = false
    private var caretShown = false

    /// Takes the next frame; returns whether it moved the page.
    @discardableResult
    mutating func add(_ grid: ProbeLogic.Grid, at stamp: Double) -> Bool {
        if let reference, let area = ScreenMotion.pageChange(reference, grid) {
            if area.cells == 0 {
                if caretShown { caretBlinks = true }
                caretShown = false
                return false
            }
            if ScreenMotion.isCaret(area) {
                caretShown = true
                return false
            }
        }
        reference = grid
        caretShown = false
        lastChange = max(lastChange, stamp)
        return true
    }
}
