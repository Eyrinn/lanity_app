// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

@testable import Lanity
import Testing

private let goalRange = 1...9999

/// Presses in `direction` every `interval`, starting at `value`, and returns the value after
/// each press.
private func hold(from value: Int, direction: Int = 1, presses: Int,
                  every interval: Duration = .milliseconds(100),
                  with acceleration: inout HoldAcceleration,
                  startingAt start: ContinuousClock.Instant = .now) -> [Int] {
    var current = value
    var values: [Int] = []
    for press in 0..<presses {
        current = acceleration.value(movedFrom: current, direction: direction,
                                     at: start + interval * press, in: goalRange)
        values.append(current)
    }
    return values
}

@Test func separateTapsMoveTheValueByOneEach() {
    var acceleration = HoldAcceleration()
    let values = hold(from: 1, presses: 30, every: .milliseconds(600), with: &acceleration)
    #expect(values.last == 31)
}

@Test func quickSeparateTapsMoveTheValueByOneEach() {
    var acceleration = HoldAcceleration()
    let values = hold(from: 1, presses: 14, every: .milliseconds(200), with: &acceleration)
    #expect(values == Array(2...15))
}

@Test func aHeldPlusMovesByOneThenByTenThenByAHundred() {
    var acceleration = HoldAcceleration()
    acceleration.press()
    let values = hold(from: 1, presses: 30, with: &acceleration)
    #expect(Array(values.prefix(10)) == Array(2...11))
    #expect(values[10] == 20)
    #expect(values[24] == 160)
    #expect(values[25] == 200)
    #expect(values[29] == 600)
}

@Test func aLongerHoldRaisesTheValueFasterThanAShortOne() {
    var acceleration = HoldAcceleration()
    acceleration.press()
    let values = hold(from: 1, presses: 60, with: &acceleration)
    let firstSecond = values[9] - 1
    let lastSecond = values[59] - values[49]
    #expect(lastSecond > firstSecond * 10)
}

@Test func aHeldPlusStopsAtTheHighestGoal() {
    var acceleration = HoldAcceleration()
    acceleration.press()
    let values = hold(from: 1, presses: 200, with: &acceleration)
    #expect(values.last == 9999)
    #expect(values.allSatisfy { goalRange.contains($0) })
}

@Test func aHeldMinusLandsOnRoundNumbersAndStopsAtOne() {
    var acceleration = HoldAcceleration()
    acceleration.press()
    let values = hold(from: 1234, direction: -1, presses: 40, with: &acceleration)
    #expect(values[9] == 1224)
    #expect(values[10] == 1220)
    #expect(values[11] == 1210)
    #expect(values[25] == 1000)
    #expect(values.last == 1)
}

@Test func aPauseOrATurnStartsAgainAtOne() {
    var acceleration = HoldAcceleration()
    acceleration.press()
    let start = ContinuousClock.now
    let held = hold(from: 1, presses: 15, with: &acceleration, startingAt: start)
    #expect(held.last == 60)

    let afterPause = acceleration.value(movedFrom: 60, direction: 1, at: start + .seconds(3), in: goalRange)
    #expect(afterPause == 61)

    let turned = acceleration.value(movedFrom: 61, direction: -1, at: start + .milliseconds(3100), in: goalRange)
    #expect(turned == 60)
}

@Test func liftingTheFingerStartsAgainAtOne() {
    var acceleration = HoldAcceleration()
    let start = ContinuousClock.now
    acceleration.press()
    let held = hold(from: 1, presses: 15, with: &acceleration, startingAt: start)
    #expect(held.last == 60)

    acceleration.release()
    acceleration.press()
    let tapped = acceleration.value(movedFrom: 60, direction: 1, at: start + .milliseconds(1600), in: goalRange)
    #expect(tapped == 61)
}

@Test func noDirectionLeavesTheValue() {
    var acceleration = HoldAcceleration()
    #expect(acceleration.value(movedFrom: 42, direction: 0, at: .now, in: goalRange) == 42)
}
