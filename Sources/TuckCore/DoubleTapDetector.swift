import Foundation

public enum ShiftSide: Sendable { case left, right }

/// Recognises two quick, clean taps of the same Shift key. Any other key, modifier or click in
/// between cancels, so typing capitals and Shift-clicking never trigger it.
///
/// It fires on the second release: Shift is up by then and can't leak into the keystrokes we send.
public struct DoubleTapDetector: Sendable {
    public var maxHold: TimeInterval = 0.25
    public var maxGap: TimeInterval = 0.30

    private var pressed: (side: ShiftSide, at: TimeInterval)?
    private var firstTap: (side: ShiftSide, at: TimeInterval)?

    public init() {}

    public mutating func shiftDown(_ side: ShiftSide, at time: TimeInterval) {
        guard pressed == nil else { return interrupt() }
        if let tap = firstTap, tap.side != side || time - tap.at > maxGap { firstTap = nil }
        pressed = (side, time)
    }

    /// Returns true when this release completes a double tap.
    public mutating func shiftUp(_ side: ShiftSide, at time: TimeInterval) -> Bool {
        guard let press = pressed, press.side == side, time - press.at <= maxHold else {
            interrupt()
            return false
        }
        pressed = nil
        if firstTap != nil {
            firstTap = nil
            return true
        }
        firstTap = (side, time)
        return false
    }

    public mutating func interrupt() {
        pressed = nil
        firstTap = nil
    }
}
