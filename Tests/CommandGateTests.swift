import Foundation

Task { @MainActor in
    let gate = CommandGate()
    let first = gate.reserve()
    let second = gate.reserve()
    let third = gate.reserve()
    let entered = await gate.enter(first)
    expect(entered)
    var order = [Int]()
    let later = Task { @MainActor in
        if await gate.enter(third) {
            order.append(3)
            gate.leave()
        }
    }
    await Task.yield()
    expect(order.isEmpty)
    gate.leave()
    let next = await gate.enter(second)
    expect(next)
    order.append(2)
    gate.leave()
    await later.value
    expectEqual(order, [2, 3])

    let held = await gate.enter(gate.reserve())
    expect(held)
    let expired = await gate.enter(gate.reserve(limit: .milliseconds(10)))
    expect(!expired)
    let stale = gate.reserve(limit: .milliseconds(1))
    try? await Task.sleep(for: .milliseconds(10))
    gate.leave()
    let late = await gate.enter(stale)
    expect(!late)
    let fresh = await gate.enter(gate.reserve())
    expect(fresh)
    let orphan = gate.reserve()
    let waiting = Task { @MainActor in await gate.enter(orphan) }
    await Task.yield()
    gate.expireAll()
    let ran = await waiting.value
    expect(!ran, "a command queued when Muse went away must not run")
    let sleeper = gate.reserve()
    gate.expireAll()
    gate.leave()
    let afterwards = await gate.enter(gate.reserve())
    expect(afterwards, "a ticket expired before its owner arrived must not hold the line")
    let sleeperRan = await gate.enter(sleeper)
    expect(!sleeperRan)
    gate.leave()
    finish("CommandGateTests")
}
dispatchMain()
