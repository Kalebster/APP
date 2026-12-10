import SwiftUI
import UIKit

/// "Ordenar segurando", as in the model: in the workout editor, half a second on the top of an exercise
/// (its icon and name) shows the exercises as in "Ordenar exercícios", with that one lifted under the
/// finger; dragging takes it to any position and releasing puts it there, back in the cards. Moving the
/// finger before the half second scrolls the screen. "Ordenar exercícios", with its arrows, stays (it is
/// also the way with VoiceOver).
///
/// The exercise held and the finger's height. Pure logic: the positions come from the cards as they were
/// laid out, in the window's coordinates.
struct EditorLift: Equatable {
    /// The position of the exercise held when it was lifted, from 0.
    let from: Int
    /// The finger's height, in the window.
    var fingerY: CGFloat
    /// The exercises of the workout, in order, when it was lifted: the move is made only on that list.
    let itemIDs: [UUID]

    /// Where the exercise held goes once released: the finger past the middle of another card takes that
    /// card's place. `frames` are the cards, in order, as laid out.
    static func destination(from: Int, fingerY: CGFloat, frames: [CGRect]) -> Int {
        guard frames.indices.contains(from) else { return from }
        var destination = from
        for (index, frame) in frames.enumerated() {
            if index < from, fingerY < frame.midY {
                destination = min(destination, index)
            }
            if index > from, fingerY > frame.midY {
                destination = max(destination, index)
            }
        }
        return destination
    }

    /// How far card `index` is drawn from its place: the card held is centered on the finger; each card it
    /// passes moves by its height and the gap between the cards, giving it room.
    static func offset(of index: Int, from: Int, fingerY: CGFloat, frames: [CGRect]) -> CGFloat {
        guard frames.indices.contains(from), frames.indices.contains(index) else { return 0 }
        if index == from {
            return fingerY - frames[from].midY
        }
        let destination = destination(from: from, fingerY: fingerY, frames: frames)
        let gap = frames.count > 1 ? frames[1].minY - frames[0].maxY : 0
        let room = frames[from].height + gap
        if from < destination, index > from, index <= destination {
            return -room
        }
        if destination < from, index >= destination, index < from {
            return room
        }
        return 0
    }

    /// The offset a list move takes (`onMove`) to put the exercise at `from` in position `to`: before the
    /// exercise at that offset, counted before it moves.
    static func moveOffset(from: Int, to: Int) -> Int {
        to > from ? to + 1 : to
    }
}

/// The touch and hold of half a second that lifts an exercise, then its drag, with the finger's height in
/// the window. Moving the finger 8 points before the half second makes it fail, so the list scrolls.
struct EditorHoldGesture: UIGestureRecognizerRepresentable {
    /// With fewer than two exercises there is nothing to reorder.
    let isEnabled: Bool
    let onLift: @MainActor (CGFloat) -> Void
    let onMove: @MainActor (CGFloat) -> Void
    /// Released (`true`), or cancelled by the system (`false`).
    let onDrop: @MainActor (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.5
        recognizer.allowableMovement = 8
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let fingerY = recognizer.location(in: nil).y
        switch recognizer.state {
        case .began:
            onLift(fingerY)
        case .changed:
            onMove(fingerY)
        case .ended:
            onDrop(true)
        case .cancelled, .failed:
            onDrop(false)
        default:
            break
        }
    }
}

/// A card of the list of "Ordenar exercícios" while an exercise is held: lifted, it is a little larger and
/// lighter, with a shadow; the others make room as it passes, unless motion is reduced.
struct EditorLiftCard: View {
    let item: WorkoutExercise
    let index: Int
    let count: Int
    let isLifted: Bool
    let offset: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        EditorOrderingRow(
            item: item,
            canMoveUp: index > 0,
            canMoveDown: index < count - 1,
            onMoveUp: {},
            onMoveDown: {}
        )
        // The insets of the list's rows in "Ordenar exercícios": 12 inside the card's left, 8 inside its right.
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .background(
            isLifted ? Theme.Colors.unplannedDayBackground : Theme.Colors.cardBackground,
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
        .scaleEffect(isLifted ? 1.03 : 1)
        .shadow(color: .black.opacity(isLifted ? 0.5 : 0), radius: 14, y: 10)
        .offset(y: offset)
        // The model's 0,18 s "ease" for the cards making room; the card held follows the finger at once.
        .animation(isLifted || reduceMotion ? nil : .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.18), value: offset)
    }
}
