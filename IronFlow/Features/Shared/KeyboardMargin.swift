import SwiftUI

/// Temporary, only on the branch prova-respostas: three ways for the margin to leave with the keyboard.
private struct MarginAtOnce: ViewModifier {
    let isTyping: Bool

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: isTyping ? Probe.marginHeight : 0)
                .allowsHitTesting(false)
        }
    }
}

private struct MarginRoom: View, Animatable {
    var height: CGFloat

    nonisolated var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    var body: some View {
        Color.clear
            .frame(height: height)
            .allowsHitTesting(false)
    }
}

private struct MarginFrameByFrame: ViewModifier {
    let isTyping: Bool

    @State private var isKeyboardShown = false

    func body(content: Content) -> some View {
        content
            // The list's own size is not animated: with the change of the focus alone, or while the keyboard leaves.
            .probeIf("value") { list in list.transaction(value: isTyping) { $0.animation = nil } }
            .probeIf("notransout") { list in list.transaction { $0.animation = nil } }
            .probeIf("typing") { list in
                list.transaction { [isOnScreen = isKeyboardShown || isTyping] in
                    if isOnScreen { $0.animation = nil }
                }
            }
            .probeIf("leaving") { list in
                list.transaction { [isLeaving = isKeyboardShown && !isTyping] in
                    if isLeaving { $0.animation = nil }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                MarginRoom(height: isTyping && !Probe.has("nomargin") ? Probe.marginHeight : 0)
                    .animation(isTyping ? nil : .smooth(duration: 0.35), value: isTyping)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                isKeyboardShown = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
                isKeyboardShown = false
            }
    }
}

private struct MarginByState: ViewModifier {
    let isTyping: Bool
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: isTyping || isShown ? Probe.marginHeight : 0)
                    .allowsHitTesting(false)
            }
            .onChange(of: isTyping) { _, isTyping in
                if isTyping {
                    isShown = true
                } else {
                    withAnimation(.smooth(duration: 0.35)) {
                        isShown = false
                    }
                }
            }
    }
}

struct ProbeMarginRoom: View {
    let isTyping: Bool

    var body: some View {
        MarginRoom(height: isTyping ? Probe.marginHeight : 0)
            .animation(isTyping ? nil : .smooth(duration: 0.35), value: isTyping)
    }
}

extension View {
    @ViewBuilder
    func keyboardMargin(isTyping: Bool) -> some View {
        if Probe.isMarginAtOnce {
            modifier(MarginAtOnce(isTyping: isTyping))
        } else if Probe.isMarginFrameByFrame {
            modifier(MarginFrameByFrame(isTyping: isTyping))
        } else {
            modifier(MarginByState(isTyping: isTyping))
        }
    }
}

/// Right on the list, inside everything that surrounds it.
struct ProbeStill: ViewModifier {
    let isTyping: Bool

    func body(content: Content) -> some View {
        content
            .probeIf("notrans") { list in list.transaction { $0.animation = nil } }
            .probeIf("valuein") { list in list.transaction(value: isTyping) { $0.animation = nil } }
    }
}

/// The OK of the keyboard: always there, as in the app, or only while a value is typed.
struct ProbeOK: ToolbarContent {
    let isTyping: Bool
    let close: () -> Void

    var body: some ToolbarContent {
        if isTyping || !Probe.has("okif") {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK", action: close)
            }
        }
    }
}
