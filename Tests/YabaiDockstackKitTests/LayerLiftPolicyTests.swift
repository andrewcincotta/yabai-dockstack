import XCTest
@testable import YabaiDockstackKit

final class LayerLiftPolicyTests: XCTestCase {
    private func win(_ id: Int, focus: Bool = false, floating: Bool = false,
                     subLayer: String? = "below") -> YabaiWindow {
        YabaiWindow(id: id, pid: id, app: "A", title: "t", frame: YRect(x: 0, y: 0, w: 1, h: 1),
                    display: 1, space: 1, stackIndex: 0, hasFocus: focus,
                    isFloating: floating, subLayer: subLayer)
    }

    private let t0 = Date(timeIntervalSince1970: 1000)

    func testLiftsOnlyTiledWindowsAtAutoDefault() {
        XCTAssertTrue(LayerLiftPolicy.shouldLift(win(1)))
        XCTAssertFalse(LayerLiftPolicy.shouldLift(win(1, floating: true, subLayer: "normal")))
        XCTAssertFalse(LayerLiftPolicy.shouldLift(win(1, subLayer: "above")))
        XCTAssertFalse(LayerLiftPolicy.shouldLift(win(1, subLayer: "normal")))
        XCTAssertFalse(LayerLiftPolicy.shouldLift(win(1, subLayer: nil)))
    }

    func testKeepsWhileUnarmedWithinGrace() {
        XCTAssertFalse(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: false, liftedAt: t0, now: t0.addingTimeInterval(0.5),
            windows: [win(1), win(2, focus: true)]))
    }

    func testReleasesWhenUnarmedPastGrace() {
        XCTAssertTrue(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: false, liftedAt: t0, now: t0.addingTimeInterval(LayerLiftPolicy.armGrace),
            windows: [win(1), win(2, focus: true)]))
    }

    func testKeepsWhileArmedAndFocused() {
        XCTAssertFalse(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: true, liftedAt: t0, now: t0.addingTimeInterval(60),
            windows: [win(1, focus: true, subLayer: "normal"), win(2)]))
    }

    func testReleasesWhenFocusMovesOn() {
        XCTAssertTrue(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: true, liftedAt: t0, now: t0,
            windows: [win(1, subLayer: "normal"), win(2, focus: true)]))
        // Nothing focused (e.g. clicked the desktop) also counts.
        XCTAssertTrue(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: true, liftedAt: t0, now: t0, windows: [win(1, subLayer: "normal")]))
    }

    func testReleasesWhenGoneOrFloating() {
        XCTAssertTrue(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: false, liftedAt: t0, now: t0, windows: [win(2, focus: true)]))
        XCTAssertTrue(LayerLiftPolicy.shouldRelease(
            liftedId: 1, armed: true, liftedAt: t0, now: t0,
            windows: [win(1, focus: true, floating: true, subLayer: "normal")]))
    }

    func testDecodesSubLayer() {
        let json = #"[{"id":1,"pid":1,"app":"A","frame":{"x":0,"y":0,"w":1,"h":1},"display":1,"space":1,"stack-index":0,"has-focus":false,"sub-layer":"below"},{"id":2,"pid":2,"app":"B","frame":{"x":0,"y":0,"w":1,"h":1},"display":1,"space":1,"stack-index":0,"has-focus":false}]"#
        let ws = YabaiWindow.decodeList(Data(json.utf8))
        XCTAssertEqual(ws.map(\.subLayer), ["below", nil])
    }
}
