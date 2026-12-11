import SwiftUI
import UIKit

/// "Ordenar segurando": in the workout editor, half a second on the top of an exercise (its icon and name)
/// shows the exercises as in "Ordenar exercícios", with that one lifted under the finger, where it was;
/// dragging takes it to any position and releasing puts it there, back in the cards. Near the top or the
/// bottom of the screen the list scrolls by itself, so every position can be reached; released without
/// moving, nothing changes. Moving the finger before the half second scrolls the screen. "Ordenar
/// exercícios", with its arrows, stays (it is also the way with VoiceOver). Unlike the model, whose list
/// starts at the top, the list starts with the exercise held under the finger, on purpose.
///
/// The exercise held, the finger's height and how far the list is scrolled. Pure logic: the positions come
/// from the cards as they were laid out, in the list's coordinates (its top is 0, not scrolled), and the
/// finger's from the window.
struct EditorLift: Equatable {
    /// The position of the exercise held when it was lifted, from 0.
    let from: Int
    /// The finger's height, in the window.
    private(set) var fingerY: CGFloat
    /// The exercises of the workout, in order, when it was lifted: the move is made only on that list.
    let itemIDs: [UUID]
    /// Where the finger lifted the exercise, in the window.
    let startFingerY: CGFloat
    /// Whether the finger has moved since the exercise was lifted: until then the list does not scroll by
    /// itself, so an exercise held near an edge and released stays in its place.
    private(set) var hasMoved = false
    /// How far the list is scrolled (its content up by that much), once its cards were laid out: `nil`
    /// before.
    private(set) var scroll: CGFloat?
    /// Where the scroll started, with the card held under the finger.
    private(set) var startScroll: CGFloat?
    /// The scroll's range: from the top of the list to its end, and as far as the start when the exercise
    /// held needed more to start under the finger.
    private(set) var scrollRange: ClosedRange<CGFloat> = 0...0

    /// The finger must move this far, in points, before the list scrolls by itself.
    static let moveThreshold: CGFloat = 10
    /// The height of the zones at the top and the bottom of the screen where the list scrolls by itself.
    static let edgeZone: CGFloat = 64
    /// The most the list scrolls in a step of the automatic scroll (about 60 a second), with the finger at
    /// the edge or past it.
    static let maxScrollStep: CGFloat = 12

    init(from: Int, fingerY: CGFloat, itemIDs: [UUID]) {
        self.from = from
        self.fingerY = fingerY
        self.itemIDs = itemIDs
        startFingerY = fingerY
    }

    /// The finger moved to `fingerY`, in the window.
    mutating func move(to fingerY: CGFloat) {
        self.fingerY = fingerY
        if abs(fingerY - startFingerY) > Self.moveThreshold {
            hasMoved = true
        }
    }

    /// The cards were laid out (`frames`, in the list's coordinates; the list `contentHeight` tall in
    /// `viewport`, in the window): the first time, the list scrolls so the card held is centered on the
    /// finger; after that, as when the keyboard closes, the range follows the list and the screen.
    mutating func place(frames: [CGRect], contentHeight: CGFloat, viewport: CGRect) {
        if startScroll == nil {
            guard frames.indices.contains(from) else { return }
            let initial = frames[from].midY - (fingerY - viewport.minY)
            startScroll = initial
            scroll = initial
        }
        guard let startScroll, let scroll else { return }
        let range = Self.scrollRange(initial: startScroll, contentHeight: contentHeight, viewportHeight: viewport.height)
        scrollRange = range
        self.scroll = min(max(scroll, range.lowerBound), range.upperBound)
    }

    /// One step of the automatic scroll, `seconds` after the last one (a 60th of a second when the screen
    /// keeps up), with the finger near an edge of `viewport` (in the window); `false` when the list did not
    /// move. The speed depends on the time, not on the steps, so a slow moment does not slow it down.
    @discardableResult
    mutating func autoScroll(in viewport: CGRect, seconds: Double = 1.0 / 60) -> Bool {
        guard let scroll, hasMoved else { return false }
        // At most 4 steps at once, so a long pause does not make it jump.
        let steps = CGFloat(min(max(seconds * 60, 0), 4))
        let step = Self.autoScrollStep(fingerY: fingerY - viewport.minY, viewportHeight: viewport.height) * steps
        let next = min(max(scroll + step, scrollRange.lowerBound), scrollRange.upperBound)
        guard next != scroll else { return false }
        self.scroll = next
        return true
    }

    /// Whether the list scrolls by itself now, in `viewport` (in the window).
    func scrollsByItself(in viewport: CGRect) -> Bool {
        guard let scroll, hasMoved else { return false }
        let step = Self.autoScrollStep(fingerY: fingerY - viewport.minY, viewportHeight: viewport.height)
        return step < 0 ? scroll > scrollRange.lowerBound : step > 0 && scroll < scrollRange.upperBound
    }

    /// The finger in the list's coordinates, with `viewport` (in the window); `nil` before the cards were
    /// laid out.
    func fingerInList(viewport: CGRect) -> CGFloat? {
        scroll.map { fingerY - viewport.minY + $0 }
    }

    /// The scroll's range: from 0 (the top of the list) to where its end meets the bottom of the screen,
    /// widened to `initial` when the card held needed it to start under the finger.
    static func scrollRange(initial: CGFloat, contentHeight: CGFloat, viewportHeight: CGFloat) -> ClosedRange<CGFloat> {
        min(initial, 0)...max(initial, contentHeight - viewportHeight)
    }

    /// The step of the automatic scroll with the finger at `fingerY` from the top of a screen
    /// `viewportHeight` tall: up (negative) in the zone at the top, down in the zone at the bottom, faster
    /// nearer the edge; 0 between them.
    static func autoScrollStep(fingerY: CGFloat, viewportHeight: CGFloat) -> CGFloat {
        let fromBottom = viewportHeight - fingerY
        if fingerY < edgeZone, fingerY <= fromBottom {
            return -maxScrollStep * min(1, (edgeZone - fingerY) / edgeZone)
        }
        if fromBottom < edgeZone {
            return maxScrollStep * min(1, (edgeZone - fromBottom) / edgeZone)
        }
        return 0
    }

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
