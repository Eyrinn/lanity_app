// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// How far one press of a stepper's plus or minus moves its value, so that a held button moves
/// the value faster the longer it is held.
///
/// A held button repeats its press at one constant rate. The stepper calls `press()` when a
/// finger touches it and `release()` when the finger lifts. Presses in the same direction
/// during one touch, each within `repeatGap` of the one before, count as one hold: the first
/// `slowPresses` of them move the value by 1, the next ones up to `fastPresses` by 10, and
/// every later one by 100. A move of 10 or 100 lands on a multiple of that size, so a held plus
/// passes through round numbers. A press after a longer pause, in the other direction, or with
/// no finger on the stepper starts again at 1. Separate taps are separate touches, so they move
/// the value by 1 each, however quick they are.
struct HoldAcceleration {
    /// The longest pause between two presses of one hold. A held button repeats its press about
    /// ten times a second.
    static let repeatGap: Duration = .milliseconds(250)
    /// The presses of a hold that move the value by 1.
    static let slowPresses = 10
    /// The presses of a hold, counted from the first, after which each press moves the value
    /// by 100. Before them, and after the slow presses, a press moves it by 10.
    static let fastPresses = 25

    private var isTouched = false
    private var lastPress: ContinuousClock.Instant?
    private var lastDirection = 0
    private var presses = 0

    /// A finger touched the stepper: the presses until `release()` can make one hold.
    mutating func press() {
        isTouched = true
    }

    /// The finger lifted from the stepper: the next press starts again at 1.
    mutating func release() {
        isTouched = false
        lastPress = nil
        presses = 0
    }

    /// The value a press moves `value` to, kept in `range`.
    ///
    /// - Parameters:
    ///   - value: The value before the press.
    ///   - direction: A positive number for the plus, a negative one for the minus. Zero
    ///     leaves the value as it is.
    ///   - instant: When the press happened.
    ///   - range: The lowest and the highest value.
    mutating func value(movedFrom value: Int, direction: Int, at instant: ContinuousClock.Instant,
                        in range: ClosedRange<Int>) -> Int {
        guard direction != 0 else { return value }
        let sign = direction > 0 ? 1 : -1
        if isTouched, let lastPress, sign == lastDirection, instant - lastPress <= Self.repeatGap {
            presses += 1
        } else {
            presses = 1
        }
        lastPress = instant
        lastDirection = sign

        let size = switch presses {
        case ...Self.slowPresses: 1
        case ...Self.fastPresses: 10
        default: 100
        }
        let moved: Int
        if sign > 0 {
            moved = value - value % size + size
        } else {
            let remainder = value % size
            moved = value - (remainder == 0 ? size : remainder)
        }
        return min(max(moved, range.lowerBound), range.upperBound)
    }
}
