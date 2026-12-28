// Keeps the host's pointer in view while a keyboard covers part of the picture.

import PunktfunkCore
import PunktfunkShared
import SwiftUI

/// How far one session's picture stands above its place. It moves only as far as the pointer needs,
/// and only between gestures.
@MainActor
public final class KeyboardLift: ObservableObject {
    /// The lift, in points.
    @Published public private(set) var height: CGFloat = 0
    /// The height the keyboard leaves free, from the top of the picture's view; infinite without one.
    var free = CGFloat.infinity { didSet { if free != oldValue { settle() } } }
    /// Fingers are on the picture. Once they lift, a second tap still finds it where the first did.
    var touched = false {
        didSet { if touched != oldValue { settle(after: TouchTuning.tapDragWindow) } }
    }
    /// The host's pointer in the picture's pixels, as this device's gestures leave it. nil until
    /// one moved it.
    var pointer: CGPoint?
    /// Where the view shows the picture, the picture's size, and the view's pixels per point.
    var placed: (() -> (at: VideoPlacement, size: CGSize, scale: CGFloat)?)? {
        didSet { pointer = nil }
    }
    private var settling: Task<Void, Never>?

    public init() {}

    var covers: Bool { free.isFinite }

    /// Follows a relative `move`, from the middle at first. The host may stretch it by an unknown
    /// amount, so while a keyboard covers the picture the place it ends at goes out instead.
    func follow(_ move: PunktfunkInputEvent) -> PunktfunkInputEvent {
        guard UInt32(move.kind) == PUNKTFUNK_INPUT_KIND_MOUSE_MOVE.rawValue,
              let size = placed?()?.size else { return move }
        let from = pointer ?? CGPoint(x: size.width / 2, y: size.height / 2)
        let to = CGPoint(
            x: (from.x + CGFloat(move.x)).clamped(to: 0...(size.width - 1)),
            y: (from.y + CGFloat(move.y)).clamped(to: 0...(size.height - 1)))
        pointer = to
        return covers
            ? .mouseMoveAbs(
                x: Int32(to.x), y: Int32(to.y),
                surfaceWidth: UInt32(size.width), surfaceHeight: UInt32(size.height))
            : move
    }

    /// Also asked for when the view or the picture changes its size.
    func settle(after delay: TimeInterval = 0) {
        settling?.cancel()
        guard !touched else { return }
        settling = Task {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            if height != wanted { height = wanted }
        }
    }

    /// The lift that shows the pointer with some room around it, nearest to the one now. While the
    /// pointer is unknown, the picture's lowest row stands on the keyboard.
    var wanted: CGFloat {
        guard covers, let (at, _, scale) = placed?() else { return 0 }
        let most = max(CGFloat(at.dstY + at.dstHeight) / scale - max(free, 0), 0)
        guard let pointer, free > 0 else { return most }
        let row = at.view(fromFrame: pointer).y / scale
        let room = free / 4
        return min(max(height, row + room - free), row - room).clamped(to: 0...most)
    }
}
