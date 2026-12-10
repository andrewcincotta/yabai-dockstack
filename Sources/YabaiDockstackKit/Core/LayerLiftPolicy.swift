import Foundation

/// Decisions for temporarily lifting a tiled window above floating ones.
///
/// yabai keeps tiled windows (sub-layer `auto`) on the "below" level and
/// floating windows on "normal", so focusing a tiled window leaves any
/// overlapping float on top. We lift it to "normal" while it has focus and
/// reset it to `auto` once focus moves on. yabai's query reports the actual
/// level, not the setting, so only windows at their auto default are lifted —
/// anything else may be an explicit user choice and is left alone.
public enum LayerLiftPolicy {
    /// How long to wait for yabai to report the lifted window focused before
    /// giving up and releasing it.
    public static let armGrace: TimeInterval = 3.0

    public static func shouldLift(_ window: YabaiWindow) -> Bool {
        !window.isFloating && window.subLayer == "below"
    }

    /// - Parameter armed: yabai has reported the lifted window focused at least once.
    public static func shouldRelease(liftedId: Int, armed: Bool, liftedAt: Date, now: Date,
                                     windows: [YabaiWindow]) -> Bool {
        guard let lifted = windows.first(where: { $0.id == liftedId }) else { return true }
        if lifted.isFloating { return true }
        if armed { return !lifted.hasFocus }
        // Not focused yet: a refresh may have raced the focus command.
        return now.timeIntervalSince(liftedAt) >= armGrace
    }
}
