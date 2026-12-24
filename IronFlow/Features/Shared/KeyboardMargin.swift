import SwiftUI

/// The room between the field being typed in and the keyboard, on the screens whose keyboard has an OK (the
/// session, the workout editor and "Corrigir treino"): their list ends this much above the keyboard. The system
/// brings the field to the end of the list's visible part, and without the room the OK, over the list on the
/// keyboard's bar, covers it. Shown at the bottom safe area only while a field has the focus.
struct KeyboardMargin: View {
    /// The OK takes 41 points above the keyboard; the field stays 9 above it.
    static let height: CGFloat = Probe.isOld ? 16 : 50

    var body: some View {
        Color.clear
            .frame(height: Self.height)
            .allowsHitTesting(false)
    }
}
