import SwiftUI

/// The parts every sheet of the Início and Treinos models shares, in the model's points at the default
/// text size: the title (17 heavy) and its explanation (13), the section titles (10 heavy, spaced 1,8),
/// the buttons (46 high, corners of 13, text 15 bold), and a height that is that of the content.
enum SheetStyle {
    /// The space from the sheet's top to its title, as in the model.
    static let topPadding: CGFloat = 29
    /// The space below the last block of the content.
    static let bottomPadding: CGFloat = 12
}

/// A sheet's title and the line that explains it.
struct SheetHeader: View {
    let title: Text
    let explanation: Text?
    /// The accessibility identifier of the explanation, for the tests that read it.
    let explanationIdentifier: String?

    init(_ title: Text, explanation: Text? = nil, explanationIdentifier: String? = nil) {
        self.title = title
        self.explanation = explanation
        self.explanationIdentifier = explanationIdentifier
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
                .scaledFont(17, weight: .heavy)
                .foregroundStyle(Theme.Colors.brightText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let explanation {
                explanation
                    .scaledFont(13, lineHeight: 1.4)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(explanationIdentifier ?? "")
            }
        }
    }
}

/// A section title inside a sheet: "TREINO", "SEXO", "ÚLTIMOS REGISTROS".
struct SheetSectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        SectionTitle(title, size: 10, tracking: 1.8)
            .foregroundStyle(Theme.Colors.secondaryText)
            // 2 points in from the blocks below it, as in the model.
            .padding(.horizontal, 2)
    }
}

/// A sheet's full-width button: white for the action ("Salvar", "Pronto"), gray for leaving
/// ("Cancelar", "Fechar"), and gray with red text for a dangerous one ("Descartar treino").
struct SheetButton: View {
    enum Kind {
        /// The action: black on white.
        case primary
        /// Leaving: light text on gray.
        case secondary
        /// A dangerous action, such as discarding: red text on gray.
        case destructive
    }

    let title: Text
    let kind: Kind
    /// Unavailable and pressed as in the prototype (`PrototypeButtonStyle`): the whole button at 35 % and 70 %.
    /// The sheets from before the base list keep 0.4 until the stage of each one.
    let usesPrototypeStyle: Bool
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 46

    init(_ title: Text, kind: Kind, usesPrototypeStyle: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.usesPrototypeStyle = usesPrototypeStyle
        self.action = action
    }

    var body: some View {
        if usesPrototypeStyle {
            Button(action: action) {
                label
            }
            .buttonStyle(PrototypeButtonStyle())
        } else {
            Button(action: action) {
                label
                    .opacity(isEnabled ? 1 : 0.4)
            }
            .buttonStyle(.plain)
        }
    }

    private var label: some View {
        title
            .scaledFont(15, weight: .bold)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                kind == .primary ? Theme.Colors.primaryButton : Theme.Colors.setFieldBackground,
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )
            .contentShape(Rectangle())
    }

    private var foreground: Color {
        switch kind {
        case .primary: Theme.Colors.primaryButtonText
        case .secondary: Theme.Colors.brightText
        case .destructive: Theme.Colors.failureSet
        }
    }
}

/// A sheet as tall as what it shows: its scrolling content and the buttons kept at its bottom (when it
/// has them) are measured, and the sheet takes their height, never leaving empty space below. Content
/// taller than the tallest sheet (the largest text sizes, the calculator) gets the tallest sheet and
/// scrolls, so nothing is cut. The sheet is the system's, of glass, with no background of its own; the
/// buttons are a bar of the scroll view (`safeAreaBar`), so content that scrolls under them gets the
/// system's edge effect and they stay legible.
struct FittedSheet<Content: View, Bottom: View>: View {
    private let content: Content
    private let bottom: Bottom
    /// Whether there are buttons kept at the bottom; without them there is no bar at all, which would
    /// otherwise take room below the content.
    private let hasBottom: Bool

    @State private var contentHeight: CGFloat?
    @State private var bottomHeight: CGFloat?
    /// The room of the tallest sheet, measured while the sheet has that height.
    @State private var largeHeight: CGFloat?
    /// The sheet's only height: the tallest until the content is measured, then the content's when it
    /// fits. It is also the selected one: a sheet already open stays where it is when only its heights
    /// change. A height above the tallest is never asked for: the system shortens the sheet, but its
    /// content then scrolls past its end.
    @State private var detent = PresentationDetent.large

    init(@ViewBuilder content: () -> Content, @ViewBuilder bottom: () -> Bottom) {
        self.content = content()
        self.bottom = bottom()
        hasBottom = true
    }

    /// A sheet whose buttons scroll with its content.
    init(@ViewBuilder content: () -> Content) where Bottom == EmptyView {
        self.content = content()
        bottom = EmptyView()
        hasBottom = false
        _bottomHeight = State(initialValue: 0)
    }

    var body: some View {
        Group {
            if hasBottom {
                scrollingContent
                    .safeAreaBar(edge: .bottom, spacing: 0) {
                        bottom
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.size.height
                            } action: { height in
                                bottomHeight = height
                                fit()
                            }
                    }
            } else {
                scrollingContent
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            guard detent == .large else { return }
            largeHeight = height
            fit()
        }
        #if DEBUG
        .modifier(DetentProbe(detent: $detent))
        #else
        .presentationDetents([detent], selection: $detent)
        #endif
        .presentationDragIndicator(.visible)
        #if DEBUG
        .modifier(IdentityProbe(name: "moldura"))
        #endif
    }

    private var scrollingContent: some View {
        ScrollView {
            content
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    contentHeight = height
                    fit()
                }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Takes the height of the content and the buttons once they and the room of the tallest sheet are
    /// measured; content that does not fit keeps the tallest sheet.
    private func fit() {
        guard let contentHeight, let bottomHeight, let largeHeight else { return }
        let height = (contentHeight + bottomHeight).rounded(.up)
        detent = height < largeHeight ? .height(height) : .large
    }
}

#if DEBUG
/// Temporary: the heights of the sheet as they are, without the selection, or none.
private struct DetentProbe: ViewModifier {
    @Binding var detent: PresentationDetent
    func body(content: Content) -> some View {
        if Probe.has("-sem-alturas") {
            content
        } else if Probe.has("-sem-escolha") {
            content.presentationDetents([detent])
        } else {
            content.presentationDetents([detent], selection: $detent)
        }
    }
}
#endif

extension View {
    /// The bar of buttons at the bottom of a sheet: a margin around them, with no background of its own
    /// (the sheet's glass shows through, and the system's edge effect keeps them legible).
    func sheetButtonBar() -> some View {
        padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 8)
    }

    /// The margins of a sheet's scrolling content.
    func sheetContentPadding() -> some View {
        padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, SheetStyle.topPadding)
            .padding(.bottom, SheetStyle.bottomPadding)
    }
}
