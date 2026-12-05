import AppKit
import ApplicationServices

public struct DockHover: Equatable {
    public let appTitle: String
    public let bundleID: String?   // from the Dock item's AXURL; preferred for matching
    public let bundleURL: URL?     // the Dock item's AXURL path; used to distinguish wrapper apps
    public let iconFrame: CGRect   // Cocoa screen coords (bottom-left origin)
}

/// Detects which Dock application icon the mouse is hovering, via a throttled
/// global mouse monitor + Accessibility hit-testing. Reports the app title and
/// the icon's screen frame; reports nil when the cursor leaves Dock items.
public final class DockWatcher {
    private let onHover: (DockHover?) -> Void
    private var monitor: Any?
    private var lastFire = Date.distantPast
    private var lastTitle: String?
    /// Deferred re-check for a move dropped by the throttle, so the cursor's
    /// final position is always evaluated.
    private var trailing: DispatchWorkItem?

    public init(onHover: @escaping (DockHover?) -> Void) { self.onHover = onHover }

    public func start() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.handleMove()
        }
    }

    public func stop() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        trailing?.cancel(); trailing = nil
        lastTitle = nil
    }

    /// Forget the last hovered icon (call when the preview is dismissed), so
    /// hovering the same icon again re-fires.
    public func reset() { lastTitle = nil }

    private func handleMove() {
        let now = Date()
        let throttle = 0.06
        let elapsed = now.timeIntervalSince(lastFire)
        guard elapsed > throttle else {
            if trailing == nil {
                let work = DispatchWorkItem { [weak self] in
                    self?.trailing = nil
                    self?.handleMove()
                }
                trailing = work
                DispatchQueue.main.asyncAfter(deadline: .now() + (throttle - elapsed) + 0.005,
                                              execute: work)
            }
            return
        }
        lastFire = now
        trailing?.cancel(); trailing = nil

        let mouse = NSEvent.mouseLocation                       // Cocoa global (bottom-left)
        let screenH = NSScreen.screens.first?.frame.height ?? 0
        let axPoint = CGPoint(x: mouse.x, y: screenH - mouse.y) // AX is top-left origin

        let system = AXUIElementCreateSystemWide()
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(axPoint.x), Float(axPoint.y), &element) == .success,
              let el = element else { reportNil(); return }

        var subroleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(el, kAXSubroleAttribute as CFString, &subroleRef)
        guard (subroleRef as? String) == "AXApplicationDockItem" else { reportNil(); return }

        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(el, kAXTitleAttribute as CFString, &titleRef)
        let title = (titleRef as? String) ?? ""
        guard !title.isEmpty else { reportNil(); return }

        if title == lastTitle { return }   // same icon: don't re-fire
        lastTitle = title

        var posRef: CFTypeRef?; var sizeRef: CFTypeRef?
        AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &posRef)
        AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &sizeRef)
        var pos = CGPoint.zero; var size = CGSize.zero
        if let p = posRef { AXValueGetValue(p as! AXValue, .cgPoint, &pos) }
        if let s = sizeRef { AXValueGetValue(s as! AXValue, .cgSize, &size) }
        let cocoa = CGRect(x: pos.x, y: screenH - pos.y - size.height,
                           width: size.width, height: size.height)

        // The Dock item's AXURL points at the .app bundle — use it to get a stable
        // bundle id (the title is a display name that may not match yabai's app name,
        // e.g. Dock "Visual Studio Code" vs yabai "Code"). Also store the raw URL so
        // callers can distinguish wrapper apps that share a bundle id with the real app.
        var urlRef: CFTypeRef?
        AXUIElementCopyAttributeValue(el, "AXURL" as CFString, &urlRef)
        var bundleID: String?
        var bundleURL: URL?
        if let nsurl = urlRef as? NSURL {
            bundleURL = nsurl as URL
            bundleID = Bundle(url: nsurl as URL)?.bundleIdentifier
        }

        onHover(DockHover(appTitle: title, bundleID: bundleID, bundleURL: bundleURL, iconFrame: cocoa))
    }

    private func reportNil() {
        if lastTitle != nil { lastTitle = nil; onHover(nil) }
    }
}
