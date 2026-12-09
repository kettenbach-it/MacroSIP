import Foundation

/// What a headset button means once the HID report has been decoded (see `HeadsetReportDecoder`).
public enum HeadsetEvent: Equatable, Sendable {
    case offHook        // hook switch went off-hook (level-type devices)
    case onHook         // hook switch went on-hook (level-type devices)
    case hookPress      // the hook button was pressed (momentary-type devices): answer or hang up
    case flash          // hook flash: answer the waiting call, else swap the held one in
    case hold
    case drop
    case mute
    case redial
}

/// What the headset shows: the LED usages Off-Hook, Ring and Mute, written as output reports.
public struct HeadsetIndicators: Equatable, Sendable {
    public var offHook = false
    public var ring = false
    public var mute = false

    public init(offHook: Bool = false, ring: Bool = false, mute: Bool = false) {
        self.offHook = offHook
        self.ring = ring
        self.mute = mute
    }
}

/// Turns HID input values of the Telephony usage page into `HeadsetEvent`s. Pure: no IOKit, so the
/// self-test exercises it directly.
///
/// Hook Switch (0x0B/0x20) comes in two flavours. A switch reports a level (1 while off-hook, 0 when
/// the user hangs up); the report descriptor marks it "no preferred state". A button reports a
/// momentary 1 for a press (the descriptor says "preferred state") and expects the host to keep
/// the hook state and show it through the Off-Hook LED. A device that claims to be a switch but
/// releases within `pressWindow` is treated as a button from then on; so is one whose release
/// arrives within `answerWindow` of the call its off-hook answered (`noteAnswered`), so a long
/// first press cannot answer and hang up in one go. The other usages (Flash, Hold, Redial, Drop,
/// Phone Mute) count on their rising edge.
public struct HeadsetReportDecoder: Equatable, Sendable {
    public enum HookStyle: Equatable, Sendable { case level, momentary }

    public static let telephonyPage: UInt32 = 0x0B
    public static let hookSwitch: UInt32 = 0x20
    public static let flash: UInt32 = 0x21
    public static let hold: UInt32 = 0x23
    public static let redial: UInt32 = 0x24
    public static let drop: UInt32 = 0x26
    public static let phoneMute: UInt32 = 0x2F
    public static let pressWindow: TimeInterval = 0.3
    /// A release this soon after the answer the press caused is the end of a long press, not a hang-up.
    public static let answerWindow: TimeInterval = 1.0

    public private(set) var hookStyle: HookStyle
    private var offHookAt: TimeInterval?
    private var answeredAt: TimeInterval?

    public init(hookHasPreferredState: Bool) {
        hookStyle = hookHasPreferredState ? .momentary : .level
    }

    /// The off-hook reported last answered a call at `now` (only matters while the hook is held down).
    public mutating func noteAnswered(at now: TimeInterval) {
        if offHookAt != nil { answeredAt = now }
    }

    public mutating func decode(page: UInt32, usage: UInt32, value: Int, at now: TimeInterval) -> HeadsetEvent? {
        guard page == Self.telephonyPage else { return nil }
        let on = value != 0
        switch usage {
        case Self.hookSwitch: return decodeHook(on, at: now)
        case Self.flash: return on ? .flash : nil
        case Self.hold: return on ? .hold : nil
        case Self.redial: return on ? .redial : nil
        case Self.drop: return on ? .drop : nil
        case Self.phoneMute: return on ? .mute : nil
        default: return nil
        }
    }

    private mutating func decodeHook(_ on: Bool, at now: TimeInterval) -> HeadsetEvent? {
        switch hookStyle {
        case .momentary:
            return on ? .hookPress : nil
        case .level:
            if on { offHookAt = now; answeredAt = nil; return .offHook }
            defer { offHookAt = nil; answeredAt = nil }
            if let t = offHookAt, now - t < Self.pressWindow {
                // Released within the window: a button, not a switch. The 1 has already been handled as
                // off-hook (the same thing a press does); the release is not a hang-up.
                hookStyle = .momentary
                return nil
            }
            if let a = answeredAt, now - a < Self.answerWindow {
                // The press answered a call and was let go within a second: a long button press, not a
                // handset put back. A button from now on, and the call stays up.
                hookStyle = .momentary
                return nil
            }
            return .onHook
        }
    }
}
