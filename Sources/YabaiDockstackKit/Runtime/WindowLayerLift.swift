import Foundation

/// Keeps at most one tiled window lifted to sub-layer `normal` (above floating
/// windows) while it has focus, and always resets it to `auto` afterwards — an
/// explicit sub-layer would otherwise stop yabai from managing its layer. See
/// `LayerLiftPolicy`. The lifted id is persisted so a crash is undone on launch.
final class WindowLayerLift {
    static let shared = WindowLayerLift()

    private let queue = DispatchQueue(label: "window.layer.lift")
    private var liftedId: Int?
    private var armed = false
    private var liftedAt = Date.distantPast
    private var client: YabaiClient?

    /// Lifts `window` if it is tiled at its auto default; releases any other
    /// lifted window first. Blocks until the sub-layer is set, so call it
    /// (off the main thread) before focusing the window.
    func lift(_ window: YabaiWindow, client: YabaiClient) {
        queue.sync {
            self.client = client
            if liftedId == window.id { return }
            releaseLocked()
            guard LayerLiftPolicy.shouldLift(window) else { return }
            client.setSubLayer(windowId: window.id, "normal")
            liftedId = window.id
            armed = false
            liftedAt = Date()
            persist()
        }
    }

    /// Fed every refresh's raw window list; releases once focus has moved on.
    func noteWindows(_ windows: [YabaiWindow]) {
        queue.async {
            guard let id = self.liftedId else { return }
            if windows.first(where: { $0.id == id })?.hasFocus == true { self.armed = true }
            if LayerLiftPolicy.shouldRelease(liftedId: id, armed: self.armed, liftedAt: self.liftedAt,
                                             now: Date(), windows: windows) {
                self.releaseLocked()
            }
        }
    }

    /// Resets the lifted window now (quit / SIGTERM).
    func releaseSync() {
        queue.sync { releaseLocked() }
    }

    /// Undoes a lift left behind by a crash or kill.
    func restoreAtLaunch(client: YabaiClient) {
        queue.sync {
            self.client = client
            let path = ConfigPaths.liftStateFile
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return }
            if let id = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
                client.setSubLayer(windowId: id, "auto")   // harmless if the window is gone
            }
            try? FileManager.default.removeItem(atPath: path)
        }
    }

    private func releaseLocked() {
        guard let id = liftedId else { return }
        client?.setSubLayer(windowId: id, "auto")
        liftedId = nil
        armed = false
        persist()
    }

    private func persist() {
        let path = ConfigPaths.liftStateFile
        if let id = liftedId {
            try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent,
                                                     withIntermediateDirectories: true)
            try? String(id).write(toFile: path, atomically: true, encoding: .utf8)
        } else {
            try? FileManager.default.removeItem(atPath: path)
        }
    }
}
