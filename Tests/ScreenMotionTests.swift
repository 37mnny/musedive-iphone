import Foundation

// iPhone 14's grid: 96 x 208 cells of about 4 pt.
let width = 96, height = 208
let blank = ProbeLogic.Grid(width: width, height: height, gray: Array(repeating: 255, count: width * height))

func painted(_ base: ProbeLogic.Grid = blank, columns: Range<Int>, rows: Range<Int>, gray: UInt8 = 0) -> ProbeLogic.Grid {
    var cells = base.gray
    for y in rows { for x in columns { cells[y * width + x] = gray } }
    return ProbeLogic.Grid(width: width, height: height, gray: cells)
}

// A caret in 17 pt body text: one or two columns, about six rows.
let caret = painted(columns: 40..<41, rows: 100..<106)
expectEqual(ScreenMotion.moved(blank, caret), false, "a blinking caret is not motion")
expectEqual(ScreenMotion.moved(caret, blank), false, "nor is it going out")
expectEqual(ScreenMotion.moved(blank, painted(columns: 40..<42, rows: 100..<106)), false, "caret across a cell edge")
expectEqual(ScreenMotion.moved(blank, painted(columns: 40..<43, rows: 90..<108)), false, "caret of the largest text size")
expectEqual(ScreenMotion.moved(blank, painted(columns: 40..<44, rows: 100..<106)), true, "four columns: wider than a caret")
expectEqual(ScreenMotion.moved(blank, painted(columns: 40..<41, rows: 80..<110)), true, "taller than any caret")
expectEqual(ScreenMotion.moved(blank, painted(columns: 40..<45, rows: 100..<105)), true, "pointer-sized change")
expectEqual(ScreenMotion.moved(blank, painted(columns: 10..<30, rows: 100..<101)), true, "thin horizontal bar")
expectEqual(ScreenMotion.moved(blank, painted(caret, columns: 10..<12, rows: 150..<152)), true,
            "a caret and a change elsewhere are more than a caret")
expectEqual(ScreenMotion.moved(blank, painted(columns: 0..<96, rows: 0..<10)), false, "status bar")
expectEqual(ScreenMotion.moved(blank, painted(columns: 0..<96, rows: 202..<208)), false, "home indicator")
expectEqual(ScreenMotion.moved(blank, painted(columns: 94..<96, rows: 40..<160)), false, "scroll indicator fading")
expectEqual(ScreenMotion.moved(blank, painted(columns: 20..<60, rows: 60..<100, gray: 245)), false,
            "below the grey step")
expectEqual(ScreenMotion.moved(blank, blank), false)
expectEqual(ScreenMotion.moved(blank, ProbeLogic.Grid(width: 96, height: 100, gray: Array(repeating: 0, count: 9600))), true,
            "pictures that cannot be compared count as motion")

var tracker = MotionTracker()
expectEqual(tracker.lastChange, 0)
expectEqual(tracker.add(blank, at: 1), true, "the first picture is the reference")
expectEqual(tracker.lastChange, 1)
expectEqual(tracker.add(caret, at: 1.5), false)
expectEqual(tracker.add(blank, at: 2), false)
expectEqual(tracker.add(caret, at: 2.5), false)
expectEqual(tracker.lastChange, 1, "a caret blinking for seconds leaves the page at rest")
let opened = painted(columns: 0..<96, rows: 30..<120, gray: 40)
expectEqual(tracker.add(opened, at: 3), true)
expectEqual(tracker.lastChange, 3)
expectEqual(tracker.add(painted(opened, columns: 50..<51, rows: 140..<146), at: 3.4), false, "caret on the new page")
expectEqual(tracker.lastChange, 3)

// A fade in small steps: each frame alone is under the grey step, together they are not.
var fade = MotionTracker()
_ = fade.add(blank, at: 0)
var moves = 0
for step in 1...8 {
    if fade.add(painted(columns: 10..<60, rows: 60..<120, gray: UInt8(255 - 6 * step)), at: Double(step) / 10) { moves += 1 }
}
expect(moves >= 2, "a slow fade still counts, got \(moves)")
expect(fade.lastChange >= 0.6, "the fade's late frames count, got \(fade.lastChange)")

// A run that resets on a new size starts again from that picture.
var resized = MotionTracker()
_ = resized.add(blank, at: 0)
let small = ProbeLogic.Grid(width: 96, height: 100, gray: Array(repeating: 0, count: 9600))
expectEqual(resized.add(small, at: 1), true)
expectEqual(resized.add(small, at: 2), false)
expectEqual(resized.lastChange, 1)

// A caret is known to blink only once a caret-shaped change went away again.
var blinking = MotionTracker()
_ = blinking.add(blank, at: 0)
_ = blinking.add(caret, at: 0.5)
expectEqual(blinking.caretBlinks, false, "shown once: could be a character")
_ = blinking.add(blank, at: 1)
expectEqual(blinking.caretBlinks, true, "shown and gone again")

// A small lasting change (a digit, a short mark) is not a blink.
var digit = MotionTracker()
_ = digit.add(blank, at: 0)
let two = painted(columns: 40..<43, rows: 100..<104)
_ = digit.add(two, at: 0.5)
_ = digit.add(two, at: 1)
expectEqual(digit.caretBlinks, false)

// screen_changed: a caret-shaped difference counts as a change unless a caret was seen blinking. Then it says
// nothing, either way: the caret alone, or a deleted thin letter or a line break next to it.
expectEqual(ActionSettle.changed(blank, caret, except: []), true, "a digit changing on a still screen")
expectEqual(ActionSettle.changed(blank, caret, except: [], caretBlinks: true), nil, "the caret blinked in between")
expectEqual(ActionSettle.changed(blank, blank, except: [], caretBlinks: true), false)
expectEqual(ActionSettle.changed(blank, painted(columns: 40..<45, rows: 100..<105), except: [], caretBlinks: true), true)
finish("ScreenMotionTests")
