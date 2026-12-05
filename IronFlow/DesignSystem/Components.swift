import SwiftUI

/// An icon of the model on a rounded square, light gray on dark gray unless told otherwise: the icons
/// of the Início summary cards, of Personalizar and of the Treinos rows. Decorative: the text next to
/// it says what it is.
struct IconTile: View {
    let icon: ImageResource
    let iconSize: CGFloat
    let cornerRadius: CGFloat
    let foreground: Color
    let background: Color
    /// The side of the square; set in points of the default text size, it grows with the text.
    @ScaledMetric private var side: CGFloat

    /// `iconSize` and `side` in points of the default text size, as in the model; both grow at the
    /// same rate, so the icon keeps its place in the square.
    init(
        _ icon: ImageResource,
        iconSize: CGFloat,
        side: CGFloat,
        cornerRadius: CGFloat,
        foreground: Color = Theme.Colors.lightAccent,
        background: Color = Theme.Colors.iconTileBackground
    ) {
        self.icon = icon
        self.iconSize = iconSize
        self.cornerRadius = cornerRadius
        self.foreground = foreground
        self.background = background
        _side = ScaledMetric(wrappedValue: side, relativeTo: .body)
    }

    var body: some View {
        AppIcon(icon, size: iconSize, relativeTo: .body)
            .foregroundStyle(foreground)
            .frame(width: side, height: side)
            .background(background, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// An icon and its title close together: 4 points apart for the session clock, 6 for "+ Adicionar série".
struct TightLabelStyle: LabelStyle {
    var spacing: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon
            configuration.title
        }
    }
}

/// "‹ Treinos": the light gray back of the screens that hide the navigation bar for the model's own top row,
/// the workout editor and the weekly plan. Text 15, 3 after the ‹, and 4 to the left of the margin so
/// the drawn ‹ lines up with the content below, as in the model.
struct TextBackButton: View {
    let title: Text
    let action: () -> Void

    init(title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = Text(title)
        self.action = action
    }

    /// A title that is not translated, such as the name of a workout ("‹ Push").
    init(verbatim title: String, action: @escaping () -> Void) {
        self.title = Text(verbatim: title)
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                AppIcon(.chevronLeft, size: 16)
                title
                    .scaledFont(15)
            }
            .foregroundStyle(Theme.Colors.lightAccent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.leading, -4)
    }
}

/// A small capsule on the highlight: "Programado" on today's workout in the Início, "HOJE" on the card
/// of today's workout in Treinos.
struct CapsuleBadge: View {
    let text: String
    let weight: Font.Weight
    let tracking: CGFloat
    let padding: EdgeInsets
    /// In points of the default text size: 10, or 9 on the rows of the sheets.
    var size: CGFloat = 10
    /// Light text on white at 10%; "NO TREINO" of the exercise picker is gray on gray.
    var foreground = Theme.Colors.highlightText
    var background = Theme.Colors.highlightBadge

    var body: some View {
        Text(verbatim: text)
            .scaledFont(size, weight: weight)
            .tracking(tracking)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(padding)
            .background(background, in: Capsule())
    }
}

/// Lays its subviews out in rows, left to right, and starts a new row when the next one does not fit:
/// the muscle group chips of today's workout, the option rows of an exercise. A subview wider than a row
/// wraps its own text. `spacing` goes between the subviews of a row, and between the rows unless
/// `lineSpacing` says otherwise.
struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat?

    private var rowGap: CGFloat {
        lineSpacing ?? spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(of: subviews, maxWidth: proposal.width ?? .infinity)
        let width = rows.map { row in row.reduce(0) { $0 + $1.width } + spacing * CGFloat(max(row.count - 1, 0)) }.max() ?? 0
        let height = rows.reduce(0) { $0 + ($1.map(\.height).max() ?? 0) } + rowGap * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var index = 0
        var y = bounds.minY
        // The rows of `sizeThatFits`, from the same proposal. Not from `bounds`: its width is the widest row,
        // rounded to the screen's pixels, and a row that filled it could come out a fraction of a point too
        // wide and lose its last subview to the next row (Elástico, run 46047186211).
        for row in rows(of: subviews, maxWidth: proposal.width ?? .infinity) {
            var x = bounds.minX
            for size in row {
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
                index += 1
            }
            y += (row.map(\.height).max() ?? 0) + rowGap
        }
    }

    /// The size of each subview, grouped in rows that fit `maxWidth`.
    private func rows(of subviews: Subviews, maxWidth: CGFloat) -> [[CGSize]] {
        var rows: [[CGSize]] = []
        var row: [CGSize] = []
        var rowWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            let needed = row.isEmpty ? size.width : rowWidth + spacing + size.width
            if !row.isEmpty && needed > maxWidth {
                rows.append(row)
                row = [size]
                rowWidth = size.width
            } else {
                row.append(size)
                rowWidth = needed
            }
        }
        if !row.isEmpty {
            rows.append(row)
        }
        return rows
    }
}

/// A section title with an action on the right in light gray, such as "Personalizar" or "Ver tudo".
/// The action keeps a touch area of at least 44 points. With the accessibility text sizes the two do not
/// fit side by side: the action goes below the title, at its left.
struct SectionHeader: View {
    let title: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    let actionIdentifier: String
    let action: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(title)
                actionButton
            }
        } else {
            HStack(alignment: .center, spacing: 8) {
                SectionTitle(title)
                Spacer(minLength: 8)
                actionButton
            }
        }
    }

    private var actionButton: some View {
        Button(action: action) {
            Text(actionTitle)
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(Theme.Colors.lightAccent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(actionIdentifier)
    }
}

/// A button dimmed as in the prototype: the whole button, its background and its text together, at 35 %
/// when unavailable (`button:disabled { opacity: .35 }`) and at 70 % while pressed
/// (`button:not(:disabled):active { opacity: .7 }`). A white button then keeps its black text readable over
/// the dark screen; the system's own dimming of an unavailable plain button left the text almost invisible.
struct PrototypeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrototypeButtonBody(configuration: configuration)
    }

    private struct PrototypeButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .compositingGroup()
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
        }
    }
}
