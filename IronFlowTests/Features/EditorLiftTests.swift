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
