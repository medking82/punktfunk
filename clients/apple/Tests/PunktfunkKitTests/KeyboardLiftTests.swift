import PunktfunkCore
import PunktfunkShared
import XCTest
@testable import PunktfunkKit

@MainActor
final class KeyboardLiftTests: XCTestCase {
    /// A picture that fills its view pixel for point, 400 of its 1080 rows above the keyboard.
    private func lift(free: CGFloat = 400, pointer: CGFloat? = nil) -> KeyboardLift {
        let lift = KeyboardLift()
        let at = VideoFit.fit.place(view: (1920, 1080), frame: (1920, 1080))
        lift.placed = { (at, CGSize(width: 1920, height: 1080), 1) }
        lift.free = free
        lift.pointer = pointer.map { CGPoint(x: 960, y: $0) }
        return lift
    }

    func testThePictureMovesOnlyAsFarAsThePointerNeeds() {
        XCTAssertEqual(lift(free: .infinity, pointer: 1070).wanted, 0)
        XCTAssertEqual(lift(pointer: 200).wanted, 0)
        XCTAssertEqual(lift(pointer: 500).wanted, 200)
        XCTAssertEqual(lift(pointer: 1070).wanted, 680)
        XCTAssertEqual(lift().wanted, 680)
    }

    func testARelativeMoveGoesOutAsAPlaceOnlyUnderAKeyboard() {
        let move = PunktfunkInputEvent.mouseMove(dx: 40, dy: -100)
        let open = lift(free: .infinity)
        XCTAssertEqual(open.follow(move).kind, move.kind)
        XCTAssertEqual(open.pointer, CGPoint(x: 1000, y: 440))
        let covered = lift(pointer: 50)
        let sent = covered.follow(move)
        XCTAssertEqual(UInt32(sent.kind), PUNKTFUNK_INPUT_KIND_MOUSE_MOVE_ABS.rawValue)
        XCTAssertEqual([sent.x, sent.y], [1000, 0])
    }

    func testThePictureWaitsForTheFingers() async throws {
        let lift = lift()
        lift.touched = true
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(lift.height, 0)
        lift.touched = false
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(lift.height, 680)
    }
}
