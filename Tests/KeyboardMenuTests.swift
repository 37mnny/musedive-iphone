import CoreGraphics

func line(_ text: String, midY: Double, x: Double = 0.2) -> (text: String, rect: CGRect) {
    (text, CGRect(x: x, y: midY - 0.01, width: 0.3, height: 0.02))
}
let menuRow = line("MuseDive", midY: 0.8)
let banner = line("MUSEDIVE", midY: 0.06)

// A notification banner names the app at the top of the screen; the globe menu opens from the key at the bottom.
expectEqual(KeyboardMenu.entry(in: [banner, menuRow]), menuRow.rect)
expectEqual(KeyboardMenu.entry(in: [banner]), nil)
expectEqual(KeyboardMenu.entry(in: [line("日本語かな", midY: 0.7), line("English", midY: 0.75)]), nil)
// OCR may change case and width.
let wide = line("ＭｕｓｅＤｉｖｅ", midY: 0.82)
expectEqual(KeyboardMenu.entry(in: [wide]), wide.rect)
let upper = line("MUSEDIVE", midY: 0.78)
expectEqual(KeyboardMenu.entry(in: [upper]), upper.rect)
// Language correction may split the name in two, as Spotlight does (AppName.spotlightNames).
let split = line("Muse Dive", midY: 0.8)
expectEqual(KeyboardMenu.entry(in: [split]), split.rect)
// The name also in the note being written, above the menu: the lowest line is the menu's.
let body = line("MuseDive のテスト", midY: 0.45)
expectEqual(KeyboardMenu.entry(in: [body, menuRow]), menuRow.rect)
expectEqual(KeyboardMenu.entry(in: [menuRow, body]), menuRow.rect)
expectEqual(KeyboardMenu.entry(in: [line("MuseDive", midY: KeyboardMenu.minMidY)]), nil)
finish("KeyboardMenu")
