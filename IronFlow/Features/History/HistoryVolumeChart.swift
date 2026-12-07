import SwiftUI

/// The volume chart of the Histórico, drawn as the prototype's (an SVG of 340 × 118 at the card's width):
/// a bar per day or per week from the base at 96, the tallest reaching 18 from the top, the current one in
/// blue, those with volume in gray and the empty ones darker and 2 high; the tallest one's tonnes above it
/// and the day's letter or the week's Monday below each bar (every other one with more than 8 bars).
/// VoiceOver reads each bar: the day or the week and its tonnes.
struct HistoryVolumeChart: View {
    let bars: [HistoryVolumeBar]
    /// "Volume por semana", for VoiceOver.
    let title: String

    /// The prototype's box and the limits of its bars.
    private enum Box {
        static let width: CGFloat = 340
        static let height: CGFloat = 118
        static let top: CGFloat = 18
        static let base: CGFloat = 96
        /// The baseline of the labels below the bars.
        static let labelBaseline: CGFloat = 112
    }

    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 10

    var body: some View {
        Canvas { context, size in
            draw(in: &context, scale: size.width / Box.width)
        }
        .aspectRatio(Box.width / Box.height, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityChildren {
            HStack {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, bar in
                    Rectangle()
                        .accessibilityLabel(Text(verbatim: bar.spokenLabel))
                        .accessibilityValue(Text(verbatim: String(localized: "\(HistorySummary.tonnesText(bar.volumeKg)) toneladas")))
                }
            }
        }
        .accessibilityIdentifier("history.chart")
    }

    private func draw(in context: inout GraphicsContext, scale: CGFloat) {
        guard !bars.isEmpty else { return }
        // In tonnes, as the prototype: the tallest bar is at least 1 t high.
        let tonnes = bars.map { $0.volumeKg / 1_000 }
        let highest = max(tonnes.max() ?? 0, 1)
        let count = CGFloat(bars.count)
        let gap: CGFloat = bars.count > 8 ? 6 : 12
        let barWidth = (Box.width - gap * (count - 1)) / count
        // The labels keep their size up to a third larger, so the weeks' dates never run into each other.
        let size = min(labelSize, 13) * scale
        let labelFont = Font.system(size: size)
        let valueFont = Font.system(size: size, weight: .bold)

        for (index, bar) in bars.enumerated() {
            let value = tonnes[index]
            let height = value > 0 ? max(4, (Box.base - Box.top) * value / highest) : 2
            let x = CGFloat(index) * (barWidth + gap)
            let rect = CGRect(x: x * scale, y: (Box.base - height) * scale, width: barWidth * scale, height: height * scale)
            let radius = min(5, barWidth / 3) * scale
            let color = bar.isCurrent ? Theme.Colors.accent : (value > 0 ? Theme.Colors.chartRule : Theme.Colors.cardBorder)
            context.fill(Path(roundedRect: rect, cornerSize: CGSize(width: radius, height: radius), style: .circular), with: .color(color))

            let center = x + barWidth / 2
            // The prototype's baselines: the middle of the digits and capitals about 3,5 above them.
            if value > 0 && value == highest {
                let label = Text(verbatim: "\(HistorySummary.decimalText(value)) t")
                    .font(valueFont)
                    .foregroundStyle(Theme.Colors.mediumText)
                let point = CGPoint(x: min(Box.width - 16, max(16, center)) * scale, y: (Box.base - height - 5 - 3.5) * scale)
                context.draw(label, at: point, anchor: .center)
            }
            if bars.count <= 8 || index % 2 == (bars.count - 1) % 2 {
                let label = Text(verbatim: bar.label)
                    .font(labelFont)
                    .foregroundStyle(Theme.Colors.dimText)
                let point = CGPoint(x: min(Box.width - 15, max(15, center)) * scale, y: (Box.labelBaseline - 3.5) * scale)
                context.draw(label, at: point, anchor: .center)
            }
        }
    }
}
