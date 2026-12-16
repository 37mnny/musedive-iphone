import Foundation

func decision(_ latest: Double, _ now: Double) -> ActionSettle.Decision {
    ActionSettle.decision(action: 0, latest: latest, now: now)
}
expectEqual(decision(0, 0.59), .waiting)
expectEqual(decision(-1, 0.6), .settled)
expectEqual(decision(0.125, 0.375), .settled)
expectEqual(decision(0.58, 0.61), .waiting)
expectEqual(decision(0.75, 0.99), .waiting)
expectEqual(decision(2.4, 2.49), .waiting)
expectEqual(decision(2.4, 2.5), .capped)
expectEqual(decision(2.4, 3), .capped)
expectEqual(decision(2.2, 2.51), .settled)

expectEqual(decision(2.25, 2.5), .capped)
expectEqual(ActionSettle.decision(action: 10, latest: 9, now: 10, verified: true), .settled)
expectEqual(ActionSettle.decision(action: 10, latest: 9.9, now: 10, verified: true), .waiting)
expectEqual(ActionSettle.decision(action: 10, latest: 10.1, now: 10.2, verified: true), .waiting)

expectEqual(ActionSettle.probe(action: 10, latest: 9, now: 10.10), .waiting)
expectEqual(ActionSettle.probe(action: 10, latest: 9, now: 10.13), .waiting, "no frame of the move yet")
expectEqual(ActionSettle.probe(action: 10, latest: 9, now: 10.5), .capped)
expectEqual(ActionSettle.probe(action: 10, latest: 10.05, now: 10.17), .settled)
expectEqual(ActionSettle.probe(action: 10, latest: 10.09, now: 10.17), .waiting)
expectEqual(ActionSettle.probe(action: 10, latest: 10.46, now: 10.5), .capped)
let base = ProbeLogic.Grid(width: 100, height: 100, gray: Array(repeating: 0, count: 10000))
let spots = [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.02, y: 0.98)]
var pixels = base.gray
for i in [5050, 9802] { for j in 0..<5 { pixels[i+j] = 255 } }
func changed() -> Bool? {
    ActionSettle.changed(base, .init(width: 100, height: 100, gray: pixels), except: spots)
}
expectEqual(changed(), false)
for j in 0..<10 { pixels[3030+j] = 255 }
expectEqual(changed(), true)
for j in 0..<10 { pixels[3030+j] = 0 }
for j in 0..<10 { pixels[300+j] = 255 }
expectEqual(changed(), false, "status bar clock")
for j in 0..<10 { pixels[1530+j] = 255 }
expectEqual(changed(), true)
expectEqual(ActionSettle.changed(base, .init(width: 100, height: 100, gray: pixels), except: spots,
                                 hiding: PhoneCommand.bannerBand), false, "banner band while top_hidden")
pixels.removeLast()
expectEqual(changed(), nil)
finish("ActionSettleTests")
