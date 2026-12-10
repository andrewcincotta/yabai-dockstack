import Foundation

/// yabai-dockstack never reads or writes the user's yabairc/skhdrc; its only
/// on-disk paths are its own (config.json, the helper scripts dir, and the
/// lifted-window state file).
public enum ConfigPaths {
    /// Id of the window WindowLayerLift raised to sub-layer `normal`, so a crash
    /// can be undone (reset to `auto`) on the next launch.
    public static var liftStateFile: String { ("~/.config/yabai-dockstack/lifted-window" as NSString).expandingTildeInPath }
    public static var scriptsDir: String { ("~/.config/yabai-dockstack/scripts" as NSString).expandingTildeInPath }
}
