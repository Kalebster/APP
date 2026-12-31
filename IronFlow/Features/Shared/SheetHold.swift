import SwiftUI
import UIKit

extension View {
    /// While `isHeld`, the sheet this view is in does not close by a drag or by a tap outside it: it stays, and
    /// `onAttempt` is called. SwiftUI only keeps it open (`interactiveDismissDisabled`), without telling.
    func holdsSheet(_ isHeld: Bool, onAttempt: @escaping @MainActor () -> Void) -> some View {
        interactiveDismissDisabled(isHeld)
            .background {
                SheetAttemptReader(onAttempt: onAttempt)
                    .accessibilityHidden(true)
            }
    }
}

/// Listens to the sheet in the place of SwiftUI, only to hear that someone tried to close it; everything goes on to
/// SwiftUI.
private struct SheetAttemptReader: UIViewControllerRepresentable {
    let onAttempt: @MainActor () -> Void

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.listener.onAttempt = onAttempt
        controller.listen()
    }

    final class Controller: UIViewController {
        let listener = SheetListener()

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            listen()
        }

        func listen() {
            guard viewIfLoaded?.window != nil, let sheet = sheetPresentationController, sheet.delegate !== listener else { return }
            listener.system = sheet.delegate
            sheet.delegate = listener
        }
    }
}

private final class SheetListener: SystemDelegateStandIn, UISheetPresentationControllerDelegate {
    var onAttempt: @MainActor () -> Void = {}

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        (system as? any UISheetPresentationControllerDelegate)?.presentationControllerDidAttemptToDismiss?(presentationController)
        onAttempt()
    }
}
