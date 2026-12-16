import Foundation

var t = CommandTiming()
expectEqual(t.line(command: "phone.screen", start: 10, end: 11, previous: nil), "cmd phone.screen ms=1000 queue=0")
t.queue = 0.25
t.pointer = 0.5
t.rounds = 2
t.settle = 0.375
t.ocr = 0.125
t.settled = true
t.changed = false
expectEqual(t.line(command: "phone.tap", start: 10, end: 12, previous: 8),
            "cmd phone.tap ms=2000 queue=250 gap=2000 pointer=500 rounds=2 settle=375 ocr=125 settled=1 changed=0")
t = CommandTiming()
t.jpeg = 0.01
t.upload = 0.5
expectEqual(t.line(command: "phone.screen", start: 120, end: 121, previous: 0),
            "cmd phone.screen ms=1000 queue=0 gap=120000 jpeg=10 upload=500")
for previous in [0.0, 130] {
    expectEqual(CommandTiming().line(command: "phone.tap secret", start: 121, end: 122, previous: previous),
                "cmd other ms=1000 queue=0")
}
t = CommandTiming()
t.cue = 0.6
expectEqual(t.line(command: "phone.key", start: 10, end: 11, previous: 9),
            "cmd phone.key ms=1000 queue=0 cue=600 gap=1000")
t = CommandTiming()
t.grids = [(0.12, 0.2), (0.13, 0.21)]
t.ocrCached = true
expectEqual(t.line(command: "phone.tap", start: 0, end: 1, previous: nil),
            "cmd phone.tap ms=1000 queue=0 before1=120 after1=200 before2=130 after2=210 ocr_cached=1")
finish("CommandTimingTests")
