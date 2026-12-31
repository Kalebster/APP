import SwiftUI
import UIKit

/// Swiping a set of the session in progress, as in the model: to the left, "Apagar" (red); to the right,
/// "Copiar" (blue). Released past 60 points, the row stays open with the button in view (84 points);
/// dragged past half its width, it acts at once. Pure logic: the screen moves the row and acts.
enum SetSwipe {
    enum Side: Equatable {
        /// To the left: the set goes away.
        case delete
        /// To the right: a copy comes right below it.
        case copy
    }

    /// What the row does when it is released.
    enum Release: Equatable {
        /// Past half its width: it acts at once.
        case act(Side)
        /// Past `openThreshold`: it stays open, with the button in view.
        case open(Side)
        case close
    }

    /// The width of the button in view while the row is open.
    static let buttonWidth: CGFloat = 84
    /// How far the row must be dragged to stay open.
    static let openThreshold: CGFloat = 60
    /// How much of the drag past half the width the row follows.
    static let resistance: CGFloat = 0.35

    /// Where the row is, dragged `translation` from `base` (0, or the open row's ±84): past half its width
    /// it follows the finger only in part.
    static func offset(base: CGFloat, translation: CGFloat, width: CGFloat) -> CGFloat {
        let x = base + translation
        let half = width / 2
        guard abs(x) > half else { return x }
        return (x < 0 ? -1 : 1) * (half + (abs(x) - half) * resistance)
    }

    /// What the row does when it is let go. A drag the system cancelled (a call, the app leaving the screen)
    /// only closes it: nothing is deleted or copied unless the finger lets go.
    static func release(offset: CGFloat, width: CGFloat, isCancelled: Bool = false) -> Release {
        guard !isCancelled else { return .close }
        if isFull(offset: offset, width: width) {
            return .act(side(of: offset))
        }
        if abs(offset) > openThreshold {
            return .open(side(of: offset))
        }
        return .close
    }

    /// Whether letting go now would act at once: the button then fills the row.
    static func isFull(offset: CGFloat, width: CGFloat) -> Bool {
        width > 0 && abs(offset) > width / 2
    }

    static func side(of offset: CGFloat) -> Side {
        offset < 0 ? .delete : .copy
    }

    /// Where the open row rests.
    static func openOffset(_ side: Side) -> CGFloat {
        side == .delete ? -buttonWidth : buttonWidth
    }
}

/// A set row that can be swiped (`SetSwipe`). Under it, as wide as the exercise's card (8 points beyond
/// the row on each side, clipped to the card), the red or blue layer with its button. The row tells the
/// screen when it starts moving (the screen closes another open row and the keyboard), when it is open or
/// closed (the screen closes it with a touch anywhere else) and when it acts. Frames are given in the
/// window's coordinates, which the list's rows and the screen share.
struct SetSwipeRow<Content: View>: View {
    /// Whether this row is the screen's open one; set to `false`, the row closes.
    let isOpen: Bool
    /// The row started moving.
    let onBegin: @MainActor () -> Void
    /// The row is open (its frame) or closed (`nil`).
    let onOpenChange: @MainActor (CGRect?) -> Void
    let onAction: @MainActor (SetSwipe.Side) -> Void
    @ViewBuilder let content: Content

    /// The room between the row and the card's edges.
    private static var cardInset: CGFloat { 8 }

    /// With "Reduzir movimento" the row opens, closes and acts at once.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGFloat = 0
    @State private var base: CGFloat = 0
    @State private var isDragging = false
    /// Between a swipe past half the width and its action: the row is going out.
    @State private var isActing = false
    /// The side of the layer under the row, kept while the row slides back so the layer stays until it
    /// is covered; `nil` with the row at rest.
    @State private var layerSide: SetSwipe.Side?
    @State private var width: CGFloat = 0
    @State private var frame: CGRect = .zero

    var body: some View {
        content
            // While it moves, the row covers the layer under it, as the card.
            .background {
                if layerSide != nil {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.Colors.cardBackground)
                }
            }
            .offset(x: offset)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .padding(.horizontal, Self.cardInset)
            .background {
                if let layerSide {
                    layer(layerSide)
                }
            }
            .clipped()
            // Its frame is read only while it moves or is open, so scrolling the list costs the rows nothing.
            .onGeometryChange(for: CGRect?.self) { [isOut = isDragging || layerSide != nil] proxy in
                isOut ? proxy.frame(in: .global) : nil
            } action: { newFrame in
                guard let newFrame else { return }
                frame = newFrame
                if isOpen, !isDragging, offset != 0 {
                    onOpenChange(newFrame)
                }
            }
            .padding(.horizontal, -Self.cardInset)
            .gesture(HorizontalPanGesture(onBegin: begin, onChange: drag, onEnd: end))
            .onChange(of: isOpen) { _, open in
                if !open, !isDragging, !isActing, offset != 0 {
                    close()
                }
            }
    }

    /// The red layer with "Apagar" at its right, or the blue one with "Copiar" at its left; dragged past
    /// half the width, the button fills it, its content 22 points from the edge.
    private func layer(_ side: SetSwipe.Side) -> some View {
        let isFull = SetSwipe.isFull(offset: offset, width: width)
        let edge: Alignment = side == .delete ? .trailing : .leading
        return RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(side == .delete ? Theme.Colors.failureSet : Theme.Colors.accent)
            .overlay(alignment: edge) {
                VanishingButton {
                    guard !isActing, !isDragging else { return }
                    act(side)
                } label: {
                    VStack(spacing: 2) {
                        AppIcon(side == .delete ? .trash : .copy, size: 18)
                        Text(side == .delete ? "Apagar" : "Copiar")
                            .scaledFont(11, weight: .bold)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: isFull ? .infinity : SetSwipe.buttonWidth, maxHeight: .infinity, alignment: isFull ? edge : .center)
                    .padding(.horizontal, isFull ? 22 : 0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(side == .delete ? Text("Apagar série") : Text("Copiar série"))
                .accessibilityIdentifier(side == .delete ? "session.set.swipe.delete" : "session.set.swipe.copy")
            }
    }

    private func begin() {
        guard !isActing else { return }
        isDragging = true
        base = offset
        onBegin()
    }

    private func drag(_ translation: CGFloat) {
        guard isDragging else { return }
        offset = SetSwipe.offset(base: base, translation: translation, width: width)
        if offset != 0 {
            layerSide = SetSwipe.side(of: offset)
        }
    }

    private func end(_ translation: CGFloat, isCancelled: Bool) {
        guard isDragging else { return }
        isDragging = false
        let position = SetSwipe.offset(base: base, translation: translation, width: width)
        switch SetSwipe.release(offset: position, width: width, isCancelled: isCancelled) {
        case .act(let side) where reduceMotion:
            act(side)
        case .act(let side):
            // The row goes all the way out, and then acts.
            isActing = true
            layerSide = side
            withAnimation(.easeOut(duration: 0.2)) {
                offset = side == .delete ? -width : width
            }
            onOpenChange(nil)
            Task { @MainActor in
                do {
                    try await Task.sleep(for: .milliseconds(200))
                } catch {
                    // Never cancelled; should it be, the row only comes back.
                    isActing = false
                    close()
                    return
                }
                act(side)
            }
        case .open(let side):
            layerSide = side
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                offset = SetSwipe.openOffset(side)
            }
            onOpenChange(frame)
        case .close:
            close()
            onOpenChange(nil)
        }
    }

    /// The row slides back; the layer goes once it is covered.
    private func close() {
        guard !reduceMotion else {
            offset = 0
            layerSide = nil
            return
        }
        withAnimation(.easeOut(duration: 0.22)) {
            offset = 0
        } completion: {
            if offset == 0, !isDragging {
                layerSide = nil
            }
        }
    }

    /// The row is back at once, and acts.
    private func act(_ side: SetSwipe.Side) {
        isActing = false
        offset = 0
        layerSide = nil
        onOpenChange(nil)
        onAction(side)
    }
}

/// A horizontal drag of one finger, which starts only when the finger moves more sideways than up or
/// down, so the list still scrolls; the list's scrolling waits for it to fail. The translation is in
/// points from where the finger touched the row (`HorizontalPanRecognizer.travel`).
private struct HorizontalPanGesture: UIGestureRecognizerRepresentable {
    let onBegin: @MainActor () -> Void
    let onChange: @MainActor (CGFloat) -> Void
    /// The drag ended at this translation; `true` when the system cancelled it instead.
    let onEnd: @MainActor (_ translation: CGFloat, _ isCancelled: Bool) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> HorizontalPanRecognizer {
        let recognizer = HorizontalPanRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: HorizontalPanRecognizer, context: Context) {
        let travel = recognizer.travel
        switch recognizer.state {
        case .began:
            onBegin()
            onChange(travel)
        case .changed:
            onChange(travel)
        case .ended:
            onEnd(travel, false)
        case .cancelled, .failed:
            onEnd(travel, true)
        default:
            break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Sideways only: 1,2 times more than up or down, as in the model.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            let translation = pan.translation(in: pan.view)
            let dx = abs(translation.x) > 0 ? abs(translation.x) : abs(velocity.x)
            let dy = abs(translation.x) > 0 ? abs(translation.y) : abs(velocity.y)
            return dx > dy * 1.2
        }

        /// The list's scrolling waits for this drag to fail, so a sideways drag never scrolls it.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            otherGestureRecognizer.view is UIScrollView
        }
    }
}

/// The system's pan, which also knows where its finger touched the screen. The system counts its translation
/// only from the moment it recognizes the drag, some 10 points after the touch, and more when the app was
/// busy meanwhile: a finger that went 90 points was counted as 38, and the row did not open.
final class HorizontalPanRecognizer: UIPanGestureRecognizer {
    /// The finger that moves the row and where it touched, in the window; `nil` between touches.
    private var finger: UITouch?
    private var startX: CGFloat = 0

    /// How far sideways the finger is from where it touched, in points, to the right when positive.
    var travel: CGFloat {
        guard let finger else { return 0 }
        return finger.location(in: nil).x - startX
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        // Only the first finger counts, to the end: measured from another one that stays when it leaves, the
        // row would jump by the distance between the two, past the half that deletes the set.
        if finger == nil, let touch = touches.first {
            finger = touch
            startX = touch.location(in: nil).x
        }
        super.touchesBegan(touches, with: event)
    }

    override func reset() {
        super.reset()
        finger = nil
    }
}

/// Over the screen while a set row is open: a touch anywhere but on that row closes it and does nothing
/// else, as the system's swipe actions do.
struct SetSwipeDismissLayer: View {
    /// The open row, in the window's coordinates.
    let hole: CGRect
    let onClose: @MainActor () -> Void

    /// Where this layer is, in the window's coordinates.
    @State private var origin: CGPoint = .zero

    var body: some View {
        Color.clear
            .contentShape(HoleShape(hole: hole.offsetBy(dx: -origin.x, dy: -origin.y)), eoFill: true)
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in onClose() }
            )
            .accessibilityHidden(true)
    }

    /// The whole view but the hole.
    private struct HoleShape: Shape {
        let hole: CGRect

        func path(in rect: CGRect) -> Path {
            var path = Path(rect)
            path.addRect(hole)
            return path
        }
    }
}
