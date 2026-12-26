import Foundation

/// Geometry only. Never start an application, inspect real screens or install observers.
@main
struct NativeQADisplayTests {
    @MainActor
    static func main() {
        typealias Display = NativeQADisplay.Display
        let main = Display(id: 1, frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                           visibleFrame: CGRect(x: 0, y: 40, width: 1440, height: 830))
        let left = Display(id: 2, frame: CGRect(x: -1280, y: -120, width: 1280, height: 800),
                           visibleFrame: CGRect(x: -1280, y: -80, width: 1280, height: 740))
        let above = Display(id: 3, frame: CGRect(x: 0, y: 900, width: 1920, height: 1080),
                            visibleFrame: CGRect(x: 0, y: 900, width: 1920, height: 1050))
        let mirror = Display(id: 4, frame: main.frame, visibleFrame: main.visibleFrame)
        let unavailable = Display(id: 5, frame: above.frame, visibleFrame: .zero)
        let choose = NativeQADisplay.preferredID(in:keyDisplay:pointer:)
        precondition(choose([], nil, nil) == nil)
        precondition(choose([main], 1, nil) == nil)
        precondition(choose([main, mirror, unavailable], 1, nil) == nil)
        precondition(choose([main, left], 2, .zero) == 1, "Keyboard focus takes priority over pointer location")
        precondition(choose([main, left], 1, nil) == 2, "A shared display edge is not mirroring")
        precondition(choose([main, left], nil, CGPoint(x: -30, y: 10)) == 1)
        precondition(choose([main, left], nil, nil) == nil)
        precondition(choose([main, left, above], 1, nil) == 3, "Choose the largest available alternate area")
        let size = CGSize(width: 640, height: 480)
        precondition(NativeQADisplay.origin(for: size, in: left.visibleFrame) == CGPoint(x: -960, y: 50))
        precondition(NativeQADisplay.origin(for: size, in: above.visibleFrame) == CGPoint(x: 640, y: 1185))
        precondition(NativeQADisplay.origin(for: CGSize(width: 1400, height: 900),
                                           in: left.visibleFrame) == CGPoint(x: -1280, y: -240))
        print("PASS native QA display selection and positioning (synthetic geometry only)")
    }
}
