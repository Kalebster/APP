import SwiftUI

/// A muscle group filter of the Exercícios tab ("Todos", "Meus", "Peito"...): a capsule on the card fill
/// with the card border; the selected one is white with black text. It answers on 44 points.
struct GroupFilterChip: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    /// The height of the capsule; the touch area grows above and below it to 44 points.
    let height: CGFloat
    let identifier: String
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(isSelected ? Theme.Colors.primaryButtonText : Theme.Colors.mediumText)
                .lineLimit(1)
                .padding(.horizontal, 13)
                .frame(minHeight: height)
                .background(isSelected ? Theme.Colors.primaryButton : Theme.Colors.cardBackground, in: Capsule())
                .overlay {
                    if !isSelected {
                        Capsule().strokeBorder(Theme.Colors.cardBorder, lineWidth: 1)
                    }
                }
                .padding(.vertical, ChipMetrics.touchExtra(for: height))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// A region of the group filters ("Tronco", "Costas"...): a group chip with a chevron, which turns up while
/// the region's muscles are open below. Chosen, it is white with black text; open because one of its
/// muscles is chosen, its name is white and its outline white at 55%. It answers on 44 points; VoiceOver
/// says whether it is open and, chosen, that a tap shows every exercise again.
struct RegionFilterChip: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    let isOpen: Bool
    /// The height of the capsule; the touch area grows above and below it to 44 points.
    let height: CGFloat
    /// Between the name and the chevron.
    let chevronSpacing: CGFloat
    let identifier: String
    let action: @MainActor () -> Void

    var body: some View {
        let isParent = isOpen && !isSelected
        Button(action: action) {
            HStack(spacing: chevronSpacing) {
                Text(title)
                    .scaledFont(13, weight: .semibold)
                    .lineLimit(1)
                AppIcon(.chevronDown, size: 10, relativeTo: .footnote)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .foregroundStyle(isSelected ? Theme.Colors.primaryButtonText : isParent ? Theme.Colors.brightText : Theme.Colors.mediumText)
            // The model's chevron goes 3 points into the margin of 13.
            .padding(.leading, 13)
            .padding(.trailing, 10)
            .frame(minHeight: height)
            .background(isSelected ? Theme.Colors.primaryButton : Theme.Colors.cardBackground, in: Capsule())
            .overlay {
                if !isSelected {
                    Capsule().strokeBorder(isParent ? Theme.Colors.openRegionBorder : Theme.Colors.cardBorder, lineWidth: 1)
                }
            }
            .padding(.vertical, ChipMetrics.touchExtra(for: height))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isOpen ? Text("aberta") : Text("fechada"))
        .accessibilityHint(isSelected ? Text("Toque para mostrar todos") : Text(verbatim: ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// An equipment filter: the icon and the name in an outlined capsule; the selected one is filled with
/// the highlight. It answers on 44 points.
struct EquipmentFilterChip: View {
    let equipment: Equipment
    let isSelected: Bool
    let height: CGFloat
    let iconSide: CGFloat
    let identifier: String
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                EquipmentIcon(equipment: equipment)
                    .frame(width: iconSide, height: iconSide)
                    .foregroundStyle(isSelected ? Theme.Colors.highlightText : Theme.Colors.lightAccent)
                Text(equipment.displayName)
                    .scaledFont(12, weight: .semibold)
                    .foregroundStyle(isSelected ? Theme.Colors.highlightText : Theme.Colors.mediumText)
                    .lineLimit(1)
            }
            .padding(.leading, 9)
            .padding(.trailing, 11)
            .frame(minHeight: height)
            .background(isSelected ? Theme.Colors.highlightBadge : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? Theme.Colors.highlightLine : Theme.Colors.cardBorder, lineWidth: 1))
            .padding(.vertical, ChipMetrics.touchExtra(for: height))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// A row of filter chips that scrolls sideways from edge to edge of the screen, its first chip aligned
/// with the screen margin. The touch areas of the chips go beyond the row without taking room.
struct FilterChipRow<Content: View>: View {
    /// The height of the chips of the row.
    let chipHeight: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                content()
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, Theme.Metrics.screenPadding, for: .scrollContent)
        .padding(.vertical, -ChipMetrics.touchExtra(for: chipHeight))
    }
}

/// Chips in lines, all of them in view, from the screen's margin: 6 points apart and 12 between the
/// lines of capsules. Each chip answers on 44 points; the touch areas of two lines meet without one
/// taking the other's.
struct FilterChipFlow<Content: View>: View {
    /// The height of the chips.
    let chipHeight: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        let touchExtra = ChipMetrics.touchExtra(for: chipHeight)
        FlowLayout(spacing: 6, lineSpacing: max(0, 12 - 2 * touchExtra)) {
            content()
        }
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .padding(.vertical, -touchExtra)
    }
}

enum ChipMetrics {
    /// What a chip answers on above and below its capsule, for a touch area of 44 points.
    static func touchExtra(for height: CGFloat) -> CGFloat {
        max(0, 44 - height) / 2
    }
}
