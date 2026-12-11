import Foundation
import SwiftUI
import Testing
@testable import IronFlow

/// "Ordenar segurando": where the exercise held goes and how far each card moves, as in the model.
@MainActor
struct EditorLiftTests {
    /// Three cards of 60 points, 12 apart: their middles are at 130, 202 and 274.
    private let frames = [
        CGRect(x: 16, y: 100, width: 370, height: 60),
        CGRect(x: 16, y: 172, width: 370, height: 60),
        CGRect(x: 16, y: 244, width: 370, height: 60),
    ]

    @Test("The finger past the middle of another card takes its place, up or down")
    func destination() {
        #expect(EditorLift.destination(from: 0, fingerY: 130, frames: frames) == 0)
        #expect(EditorLift.destination(from: 0, fingerY: 202, frames: frames) == 0, "On the middle is not past it")
        #expect(EditorLift.destination(from: 0, fingerY: 203, frames: frames) == 1)
        #expect(EditorLift.destination(from: 0, fingerY: 280, frames: frames) == 2)
        #expect(EditorLift.destination(from: 0, fingerY: 2_000, frames: frames) == 2, "Below the list: the last place")
        #expect(EditorLift.destination(from: 2, fingerY: 260, frames: frames) == 2)
        #expect(EditorLift.destination(from: 2, fingerY: 190, frames: frames) == 1)
        #expect(EditorLift.destination(from: 2, fingerY: 120, frames: frames) == 0)
        #expect(EditorLift.destination(from: 2, fingerY: -500, frames: frames) == 0, "Above the list: the first place")
        #expect(EditorLift.destination(from: 1, fingerY: 202, frames: frames) == 1)
    }

    @Test("The card held is centered on the finger and the cards it passes make room for it")
    func offsets() {
        // The first card held over the second: the second goes up by the first card's 60 and the gap of 12.
        #expect(EditorLift.offset(of: 0, from: 0, fingerY: 210, frames: frames) == 80)
        #expect(EditorLift.offset(of: 1, from: 0, fingerY: 210, frames: frames) == -72)
        #expect(EditorLift.offset(of: 2, from: 0, fingerY: 210, frames: frames) == 0)

        // The last card held at the top: the two others go down.
        #expect(EditorLift.offset(of: 2, from: 2, fingerY: 120, frames: frames) == -154)
        #expect(EditorLift.offset(of: 0, from: 2, fingerY: 120, frames: frames) == 72)
        #expect(EditorLift.offset(of: 1, from: 2, fingerY: 120, frames: frames) == 72)

        // Still in its place: nothing else moves.
        #expect(EditorLift.offset(of: 0, from: 1, fingerY: 205, frames: frames) == 0)
        #expect(EditorLift.offset(of: 2, from: 1, fingerY: 205, frames: frames) == 0)
    }

    @Test("The room is the height of the card held, which can be taller than the others")
    func roomOfATallCard() {
        let tall = [
            CGRect(x: 16, y: 100, width: 370, height: 100),
            CGRect(x: 16, y: 212, width: 370, height: 60),
            CGRect(x: 16, y: 284, width: 370, height: 60),
        ]
        #expect(EditorLift.destination(from: 0, fingerY: 320, frames: tall) == 2)
        #expect(EditorLift.offset(of: 1, from: 0, fingerY: 320, frames: tall) == -112)
        #expect(EditorLift.offset(of: 2, from: 0, fingerY: 320, frames: tall) == -112)
    }

    @Test("Without the cards laid out, nothing moves")
    func withoutFrames() {
        #expect(EditorLift.destination(from: 1, fingerY: 500, frames: []) == 1)
        #expect(EditorLift.offset(of: 1, from: 1, fingerY: 500, frames: []) == 0)
        #expect(EditorLift.offset(of: 5, from: 0, fingerY: 500, frames: frames) == 0)
    }

    /// The screen the list shows, in the window: 700 points from 100.
    private let viewport = CGRect(x: 0, y: 100, width: 402, height: 700)

    /// 14 cards of 60 points, 12 apart, under a title of 60: their middles are at 90, 162… 1026, in a list
    /// 1068 tall.
    private var longList: (frames: [CGRect], height: CGFloat) {
        let frames = (0..<14).map { CGRect(x: 16, y: 60 + CGFloat($0) * 72, width: 370, height: 60) }
        return (frames, 1_068)
    }

    /// Scrolls `lift` by itself until it stops, as the screen does about 60 times a second.
    private func scrollUntilItStops(_ lift: inout EditorLift) -> Int {
        var steps = 0
        while steps < 1_000, lift.autoScroll(in: viewport) {
            steps += 1
        }
        return steps
    }

    @Test("Lifted, the card held starts under the finger; released without moving, it stays in its place")
    func liftedUnderTheFinger() throws {
        let itemIDs = (0..<3).map { _ in UUID() }
        // The second card, held 300 points down the screen (400 in the window).
        var lift = EditorLift(from: 1, fingerY: 400, itemIDs: itemIDs)
        #expect(lift.fingerInList(viewport: viewport) == nil, "Not laid out yet")
        let scrolledBeforeLayout = lift.autoScroll(in: viewport)
        #expect(!scrolledBeforeLayout)

        lift.place(frames: frames, contentHeight: 316, viewport: viewport)
        // The list goes down 98 points, so the card's middle (202) is under the finger.
        #expect(lift.scroll == -98)
        #expect(lift.scrollRange == -98 ... -98, "A short list does not scroll")
        let finger = try #require(lift.fingerInList(viewport: viewport))
        #expect(finger == 202)
        #expect(EditorLift.offset(of: 1, from: 1, fingerY: finger, frames: frames) == 0)
        #expect(EditorLift.destination(from: 1, fingerY: finger, frames: frames) == 1)

        // Laid out again: it stays where it started.
        lift.place(frames: frames, contentHeight: 316, viewport: viewport.offsetBy(dx: 0, dy: 50))
        #expect(lift.scroll == -98)

        // A tremor of the finger is not a move.
        lift.move(to: 405)
        #expect(!lift.hasMoved)
        let trembling = try #require(lift.fingerInList(viewport: viewport))
        #expect(EditorLift.destination(from: 1, fingerY: trembling, frames: frames) == 1)
    }

    @Test("Held near an edge and released without moving, the list does not scroll by itself")
    func heldNearAnEdge() {
        let list = longList
        // The last card, held 10 points above the bottom of the screen.
        var lift = EditorLift(from: 13, fingerY: 790, itemIDs: (0..<14).map { _ in UUID() })
        lift.place(frames: list.frames, contentHeight: list.height, viewport: viewport)
        #expect(!lift.scrollsByItself(in: viewport))
        let scrolledHeldStill = lift.autoScroll(in: viewport)
        #expect(!scrolledHeldStill)
        lift.move(to: 795)
        let scrolledAfterATremor = lift.autoScroll(in: viewport)
        #expect(!scrolledAfterATremor)
        let finger = lift.fingerInList(viewport: viewport) ?? 0
        #expect(EditorLift.destination(from: 13, fingerY: finger, frames: list.frames) == 13)
    }

    @Test("Near the bottom the list scrolls by itself to its end, near the top to its start: every place can be reached")
    func scrollsToEveryPlace() throws {
        let list = longList
        let itemIDs = (0..<14).map { _ in UUID() }

        // The first card, held 100 points down the screen, taken to its bottom.
        var down = EditorLift(from: 0, fingerY: 200, itemIDs: itemIDs)
        down.place(frames: list.frames, contentHeight: list.height, viewport: viewport)
        #expect(down.scroll == -10)
        #expect(down.scrollRange == -10...368)
        down.move(to: 790)
        #expect(down.hasMoved)
        #expect(down.scrollsByItself(in: viewport))
        let stepsDown = scrollUntilItStops(&down)
        #expect(stepsDown > 0)
        #expect(down.scroll == 368, "The end of the list meets the bottom of the screen")
        #expect(!down.scrollsByItself(in: viewport))
        let bottom = try #require(down.fingerInList(viewport: viewport))
        #expect(EditorLift.destination(from: 0, fingerY: bottom, frames: list.frames) == 13)

        // The last card, held in the middle of the screen, taken above its top.
        var up = EditorLift(from: 13, fingerY: 500, itemIDs: itemIDs)
        up.place(frames: list.frames, contentHeight: list.height, viewport: viewport)
        #expect(up.scroll == 626)
        #expect(up.scrollRange == 0...626)
        up.move(to: 90)
        let stepsUp = scrollUntilItStops(&up)
        #expect(stepsUp > 0)
        #expect(up.scroll == 0)
        let top = try #require(up.fingerInList(viewport: viewport))
        #expect(EditorLift.destination(from: 13, fingerY: top, frames: list.frames) == 0)

        // Back between the zones, it stops.
        up.move(to: 450)
        #expect(!up.scrollsByItself(in: viewport))
        let scrolledBetweenZones = up.autoScroll(in: viewport)
        #expect(!scrolledBetweenZones)
    }

    @Test("When the screen grows after the list was placed, as when the keyboard closes, the scroll stops at the new end")
    func screenGrows() {
        let list = longList
        // Placed with the keyboard open: 400 points of screen.
        var lift = EditorLift(from: 0, fingerY: 200, itemIDs: (0..<14).map { _ in UUID() })
        let short = CGRect(x: 0, y: 100, width: 402, height: 400)
        lift.place(frames: list.frames, contentHeight: list.height, viewport: short)
        #expect(lift.scrollRange == -10...668)
        lift.move(to: 495)
        while lift.autoScroll(in: short) {}
        #expect(lift.scroll == 668)

        // The keyboard closed: 700 points. The card held stays under the finger where it can.
        lift.place(frames: list.frames, contentHeight: list.height, viewport: viewport)
        #expect(lift.scrollRange == -10...368)
        #expect(lift.scroll == 368)
    }

    @Test("The automatic scroll goes as far as the time since the last step asks, at most 4 steps at once")
    func autoScrollFollowsTheTime() {
        let list = longList
        var lift = EditorLift(from: 0, fingerY: 200, itemIDs: (0..<14).map { _ in UUID() })
        lift.place(frames: list.frames, contentHeight: list.height, viewport: viewport)
        // 20 points below the bottom of the screen: the most, 12 points a 60th of a second.
        lift.move(to: 820)
        let scrolledTwoSteps = lift.autoScroll(in: viewport, seconds: 1.0 / 30)
        #expect(scrolledTwoSteps)
        #expect(lift.scroll == 14)
        let scrolledFourSteps = lift.autoScroll(in: viewport, seconds: 2)
        #expect(scrolledFourSteps)
        #expect(lift.scroll == 62)
    }

    @Test("The list scrolls faster nearer the edge, and not at all between the zones")
    func autoScrollStep() {
        #expect(EditorLift.autoScrollStep(fingerY: 350, viewportHeight: 700) == 0)
        #expect(EditorLift.autoScrollStep(fingerY: 64, viewportHeight: 700) == 0)
        #expect(EditorLift.autoScrollStep(fingerY: 32, viewportHeight: 700) == -6)
        #expect(EditorLift.autoScrollStep(fingerY: 0, viewportHeight: 700) == -12)
        #expect(EditorLift.autoScrollStep(fingerY: -40, viewportHeight: 700) == -12, "Above the screen: the most")
        #expect(EditorLift.autoScrollStep(fingerY: 636, viewportHeight: 700) == 0)
        #expect(EditorLift.autoScrollStep(fingerY: 668, viewportHeight: 700) == 6)
        #expect(EditorLift.autoScrollStep(fingerY: 760, viewportHeight: 700) == 12, "Below the screen: the most")
        // A screen shorter than both zones: the nearer edge.
        #expect(EditorLift.autoScrollStep(fingerY: 40, viewportHeight: 100) == -4.5)
        #expect(EditorLift.autoScrollStep(fingerY: 60, viewportHeight: 100) == 4.5)
    }

    @Test("The scroll goes from the top of the list to its end, and as far as the start needed")
    func scrollRange() {
        #expect(EditorLift.scrollRange(initial: 100, contentHeight: 1_000, viewportHeight: 700) == 0...300)
        #expect(EditorLift.scrollRange(initial: -50, contentHeight: 1_000, viewportHeight: 700) == -50...300)
        #expect(EditorLift.scrollRange(initial: 500, contentHeight: 1_000, viewportHeight: 700) == 0...500)
        #expect(EditorLift.scrollRange(initial: 20, contentHeight: 300, viewportHeight: 700) == 0...20)
    }

    @Test("The offset of the list's move puts the exercise in the place chosen")
    func moveOffset() {
        #expect(EditorLift.moveOffset(from: 0, to: 2) == 3)
        #expect(EditorLift.moveOffset(from: 2, to: 0) == 0)
        #expect(EditorLift.moveOffset(from: 1, to: 2) == 3)
        #expect(EditorLift.moveOffset(from: 2, to: 1) == 1)

        var names = ["Supino", "Inclinado", "Desenvolvimento"]
        names.move(fromOffsets: IndexSet(integer: 0), toOffset: EditorLift.moveOffset(from: 0, to: 2))
        #expect(names == ["Inclinado", "Desenvolvimento", "Supino"])
        names.move(fromOffsets: IndexSet(integer: 2), toOffset: EditorLift.moveOffset(from: 2, to: 0))
        #expect(names == ["Supino", "Inclinado", "Desenvolvimento"])
        names.move(fromOffsets: IndexSet(integer: 1), toOffset: EditorLift.moveOffset(from: 1, to: 2))
        #expect(names == ["Supino", "Desenvolvimento", "Inclinado"])
    }
}
