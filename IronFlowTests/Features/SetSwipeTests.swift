import CoreGraphics
import Testing
@testable import IronFlow

/// Swiping a set of the session, as in the model: past 60 points the row stays open with its button in
/// view (84 points), past half its width it acts at once; beyond half, it follows the finger only in part.
struct SetSwipeTests {
    /// The width of a set row on a 402-point screen.
    private let width: CGFloat = 338

    @Test("Up to half the width the row follows the finger; beyond, a third of the way")
    func offset() {
        #expect(SetSwipe.offset(base: 0, translation: -40, width: width) == -40)
        #expect(SetSwipe.offset(base: 0, translation: 120, width: width) == 120)
        #expect(SetSwipe.offset(base: 0, translation: -169, width: width) == -169)
        #expect(SetSwipe.offset(base: 0, translation: -269, width: width) == -(169 + 100 * SetSwipe.resistance))
        #expect(SetSwipe.offset(base: 0, translation: 269, width: width) == 169 + 100 * SetSwipe.resistance)
        // From an open row, the drag adds to where it rests.
        #expect(SetSwipe.offset(base: -84, translation: -20, width: width) == -104)
        #expect(SetSwipe.offset(base: -84, translation: 84, width: width) == 0)
        #expect(SetSwipe.offset(base: 84, translation: -100, width: width) == -16)
    }

    @Test("Released: closed up to 60 points, open beyond, and acting past half the width")
    func release() {
        #expect(SetSwipe.release(offset: 0, width: width) == .close)
        #expect(SetSwipe.release(offset: -60, width: width) == .close)
        #expect(SetSwipe.release(offset: 60, width: width) == .close)
        #expect(SetSwipe.release(offset: -61, width: width) == .open(.delete))
        #expect(SetSwipe.release(offset: 61, width: width) == .open(.copy))
        #expect(SetSwipe.release(offset: -169, width: width) == .open(.delete))
        #expect(SetSwipe.release(offset: -170, width: width) == .act(.delete))
        #expect(SetSwipe.release(offset: 170, width: width) == .act(.copy))
        // Before the row has a width, it never acts.
        #expect(SetSwipe.release(offset: -100, width: 0) == .open(.delete))
    }

    /// What the row does when the finger that touched it with the row at `base` leaves `translation` points away.
    private func released(from base: CGFloat, by translation: CGFloat) -> SetSwipe.Release {
        SetSwipe.release(offset: SetSwipe.offset(base: base, translation: translation, width: width), width: width)
    }

    @Test("From a closed row, 59 points close it and 61 open it")
    func releasedFromClosed() {
        #expect(released(from: 0, by: -59) == .close)
        #expect(released(from: 0, by: 59) == .close)
        #expect(released(from: 0, by: -61) == .open(.delete))
        #expect(released(from: 0, by: 61) == .open(.copy))
    }

    @Test("From an open row, the drag counts from where it rests, both ways", arguments: [SetSwipe.Side.delete, .copy])
    func releasedFromOpen(side: SetSwipe.Side) {
        let base = SetSwipe.openOffset(side)
        // Towards the middle of the row, whichever side is open.
        let back: CGFloat = side == .delete ? 1 : -1
        let other: SetSwipe.Side = side == .delete ? .copy : .delete
        #expect(released(from: base, by: back * 23) == .open(side))
        #expect(released(from: base, by: back * 25) == .close)
        #expect(released(from: base, by: back * 143) == .close)
        #expect(released(from: base, by: back * 145) == .open(other))
        // Further the way it is open: past half the width it acts.
        #expect(released(from: base, by: back * -85) == .open(side))
        #expect(released(from: base, by: back * -86) == .act(side))
    }

    @Test("A drag the system cancels only closes the row, wherever it was")
    func cancelledRelease() {
        #expect(SetSwipe.release(offset: -170, width: width, isCancelled: true) == .close)
        #expect(SetSwipe.release(offset: 170, width: width, isCancelled: true) == .close)
        #expect(SetSwipe.release(offset: -100, width: width, isCancelled: true) == .close)
        #expect(SetSwipe.release(offset: -170, width: width, isCancelled: false) == .act(.delete))
    }

    @Test("To the left deletes, to the right copies; open, the row rests at the button's width")
    func sides() {
        #expect(SetSwipe.side(of: -1) == .delete)
        #expect(SetSwipe.side(of: 1) == .copy)
        #expect(SetSwipe.openOffset(.delete) == -84)
        #expect(SetSwipe.openOffset(.copy) == 84)
        #expect(SetSwipe.buttonWidth == 84)
        #expect(SetSwipe.openThreshold == 60)
        #expect(SetSwipe.isFull(offset: -170, width: width))
        #expect(!SetSwipe.isFull(offset: -169, width: width))
    }
}
