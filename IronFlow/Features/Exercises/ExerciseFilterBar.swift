import SwiftUI

/// The search and the filters of the exercise lists (the Exercícios tab and the exercise picker): the
/// search field, the group chips in two layers and the equipment of the chosen group in one row that
/// scrolls sideways, 14 points apart and 8 between the chips of the groups and those of the equipment.
///
/// The first line has "Todos", "Meus", the regions ("Tronco ⌄"...) and the groups in no region ("Corpo
/// inteiro"). A tap on a region filters the whole region and opens, 12 points below, the box of its
/// muscles; a tap on a muscle filters only it, and its region gets a white outline; a tap on the region
/// chosen goes back to "Todos". A tap on an equipment chooses it, a second tap unchooses it; choosing a
/// group keeps the equipment only if the group has it.
struct ExerciseFilterBar: View {
    let items: [ExerciseCatalog.Item]
    /// The group shown (`ExerciseCatalog.groupFilter`), which may differ from the one chosen.
    let group: ExerciseCatalog.GroupFilter
    let equipmentChoices: [Equipment]
    /// The equipment shown (`ExerciseCatalog.equipment(_:for:in:)`).
    let equipment: Equipment?
    @Binding var searchText: String
    @Binding var chosenGroup: ExerciseCatalog.GroupFilter
    @Binding var chosenEquipment: Equipment?
    /// The first part of the accessibility identifiers ("exercises", "picker").
    let identifierPrefix: String
    /// In the Exercícios tab, "Meus" is also offered for an archived exercise of the user's own.
    var hasArchivedCustom = false
    /// Between a region's name and its chevron: 6 points in the Exercícios tab, 7 in the picker, as in the
    /// model.
    var regionChevronSpacing: CGFloat = 6

    @ScaledMetric(relativeTo: .footnote) private var groupChipHeight: CGFloat = 32
    @ScaledMetric(relativeTo: .caption) private var equipmentChipHeight: CGFloat = 30
    @ScaledMetric(relativeTo: .caption) private var chipIconSide: CGFloat = 14

    var body: some View {
        let layout = ExerciseCatalog.groupChips(in: items, hasArchivedCustom: hasArchivedCustom, shown: group)
        VStack(alignment: .leading, spacing: 0) {
            ExerciseSearchField(text: $searchText, identifierPrefix: identifierPrefix)
                .padding(.horizontal, Theme.Metrics.screenPadding)
            FilterChipFlow(chipHeight: groupChipHeight) {
                ForEach(layout.top, id: \.self) { (filter: ExerciseCatalog.GroupFilter) in
                    chip(filter, openRegion: layout.openRegion)
                }
            }
            .padding(.top, 14)
            if let region = layout.openRegion, !layout.muscles.isEmpty {
                muscleBox(region, muscles: layout.muscles)
                    .padding(.top, 12)
            }
            // "Meus" has no equipment to choose.
            if !equipmentChoices.isEmpty {
                equipmentChips
                    .padding(.top, 8)
            }
        }
    }

    /// A chip of the group filters: a region, with its chevron, or "Todos", "Meus" or a group.
    @ViewBuilder
    private func chip(_ filter: ExerciseCatalog.GroupFilter, openRegion: MuscleRegion?) -> some View {
        if case .region(let region) = filter {
            RegionFilterChip(
                title: region.displayName,
                isSelected: filter == group,
                isOpen: region == openRegion,
                height: groupChipHeight,
                chevronSpacing: regionChevronSpacing,
                identifier: identifier(of: filter)
            ) {
                choose(ExerciseCatalog.filter(tapping: filter, shown: group))
            }
        } else {
            GroupFilterChip(
                title: title(of: filter),
                isSelected: filter == group,
                height: groupChipHeight,
                identifier: identifier(of: filter)
            ) {
                choose(filter)
            }
        }
    }

    /// The muscles of the open region with exercises, in lines inside a rounded box, 9 points from its
    /// edge; VoiceOver reads it as the group "Músculos de Costas".
    private func muscleBox(_ region: MuscleRegion, muscles: [ExerciseCatalog.GroupFilter]) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let touchExtra = ChipMetrics.touchExtra(for: groupChipHeight)
        return FlowLayout(spacing: 6, lineSpacing: max(0, 12 - 2 * touchExtra)) {
            ForEach(muscles, id: \.self) { (filter: ExerciseCatalog.GroupFilter) in
                chip(filter, openRegion: region)
            }
        }
        .padding(.vertical, -touchExtra)
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.muscleBoxBackground, in: shape)
        .overlay(shape.strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Músculos de \(String(localized: region.displayName))"))
        .accessibilityIdentifier("\(identifierPrefix).muscles")
        .padding(.horizontal, Theme.Metrics.screenPadding)
    }

    /// The equipment of the chosen group: a tap chooses one, a second tap unchooses it.
    private var equipmentChips: some View {
        FilterChipRow(chipHeight: equipmentChipHeight) {
            ForEach(equipmentChoices, id: \.self) { (choice: Equipment) in
                EquipmentFilterChip(
                    equipment: choice,
                    isSelected: choice == equipment,
                    height: equipmentChipHeight,
                    iconSide: chipIconSide,
                    identifier: "\(identifierPrefix).equipment.\(choice.rawValue)"
                ) {
                    chosenEquipment = choice == equipment ? nil : choice
                }
            }
        }
    }

    /// Chooses a group; the equipment chosen stays only if the group has exercises with it.
    private func choose(_ filter: ExerciseCatalog.GroupFilter) {
        chosenGroup = filter
        chosenEquipment = ExerciseCatalog.equipment(chosenEquipment, for: filter, in: items)
    }

    private func title(of filter: ExerciseCatalog.GroupFilter) -> LocalizedStringResource {
        switch filter {
        case .all: "Todos"
        case .mine: "Meus"
        case .region(let region): region.displayName
        case .group(let group): group.displayName
        }
    }

    private func identifier(of filter: ExerciseCatalog.GroupFilter) -> String {
        switch filter {
        case .all: "\(identifierPrefix).filter.all"
        case .mine: "\(identifierPrefix).filter.mine"
        case .region(let region): "\(identifierPrefix).filter.region.\(region.rawValue)"
        case .group(let group): "\(identifierPrefix).filter.\(group.rawValue)"
        }
    }
}

/// The search of an exercise list, in a field of its own: the magnifying glass, the text and, with text,
/// the button that clears it. A tap anywhere in the field starts typing.
struct ExerciseSearchField: View {
    @Binding var text: String
    /// The first part of the accessibility identifiers ("exercises", "picker").
    let identifierPrefix: String

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 40
    @ScaledMetric(relativeTo: .subheadline) private var iconSide: CGFloat = 15

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(spacing: 8) {
            AppIcon(.search, size: 15, relativeTo: .subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
            TextField("Buscar exercício", text: $text, prompt: Text("Buscar exercício").foregroundStyle(Theme.Colors.dimText))
                .scaledFont(14)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFocused)
                .accessibilityIdentifier("\(identifierPrefix).search")
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: iconSide))
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -12)
                .padding(.trailing, -10)
                .accessibilityLabel(Text("Limpar busca"))
                .accessibilityIdentifier("\(identifierPrefix).search.clear")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: height)
        .background(Theme.Colors.cardBackground, in: shape)
        .overlay(shape.strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
        .contentShape(shape)
        .onTapGesture {
            isFocused = true
        }
    }
}
