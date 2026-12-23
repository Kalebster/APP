import SwiftUI
import UIKit

/// SF Pro, the system font, at a size given in points of the default text size, growing and shrinking
/// with Dynamic Type like the text style of about that size does. The models are drawn in points: this
/// keeps their sizes at the default text size and follows the user's setting at any other. The system
/// font follows the Bold Text setting by itself.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let shrink: CGFloat

    init(size: CGFloat, weight: Font.Weight, shrink: CGFloat) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .closest(toPoints: size))
        self.weight = weight
        self.shrink = shrink
    }

    func body(content: Content) -> some View {
        // A fixed size: `size` already follows Dynamic Type, and a font relative to a text style would
        // grow a second time.
        content.font(.system(size: size * shrink, weight: weight))
    }
}

/// The model's CSS `line-height` for a text of SF Pro at `size` and `weight`, scaled like `ScaledFont`:
/// each line takes `lineHeight` times the size, as in the model, instead of the font's own height (`nil`:
/// the font's own, the model's `normal`). Only the texts that set a line height have it, and those that
/// take the line in whole points as the prototype's WebKit does (`roundsDown`).
private struct ScaledLineHeight: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let lineHeight: CGFloat?
    private let roundsDown: Bool
    private let shrink: CGFloat
    @Environment(\.displayScale) private var displayScale

    init(size: CGFloat, weight: Font.Weight, lineHeight: CGFloat?, roundsDown: Bool, shrink: CGFloat) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .closest(toPoints: size))
        self.weight = weight
        self.lineHeight = lineHeight
        self.roundsDown = roundsDown
        self.shrink = shrink
    }

    func body(content: Content) -> some View {
        let size = size * shrink
        let lineHeight = lineHeight ?? SystemFont.lineHeight(size: size, weight: weight) / size
        let metrics = LineHeightMetrics(size: size, weight: weight, lineHeight: lineHeight, displayScale: displayScale, roundsDown: roundsDown)
        return content
            .lineSpacing(metrics.lineSpacing)
            .padding(.vertical, metrics.edgePadding)
    }
}

/// SF Pro, as iOS draws it.
enum SystemFont {
    /// The height iOS gives a line of the system font at `size` points and `weight`: the model's
    /// `line-height: normal`. It is the font's own, and it changes with the size: the font switches from
    /// its Text design to its Display design at 20 points.
    static func lineHeight(size: CGFloat, weight: Font.Weight) -> CGFloat {
        UIFont.systemFont(ofSize: size, weight: weight.uiFontWeight).lineHeight
    }

    /// How much a wrapped text at `size` points and `weight` must shrink for its widest word to fit in
    /// `width`, so no word is broken in two: 1 when every word fits already.
    static func shrinkToFitWords(of text: String, size: CGFloat, weight: Font.Weight, tracking: CGFloat = 0, in width: CGFloat) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: weight.uiFontWeight),
            .kern: tracking,
        ]
        let widest = text.split(separator: " ")
            .map { NSAttributedString(string: String($0), attributes: attributes).size().width }
            .max() ?? 0
        guard width > 0, widest > width else { return 1 }
        // Half a point to spare, as the text is laid out in whole pixels.
        return (width - 0.5) / widest
    }
}

extension Font.Weight {
    /// The same weight for UIKit.
    var uiFontWeight: UIFont.Weight {
        switch self {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        default: .regular
        }
    }
}

/// How a text of SF Pro at `size` points and `weight` takes the model's CSS `line-height` (1,05 for the
/// big titles, 1,4 for the texts of the sheets): as in CSS, half of what each line gains (or loses) over
/// the font's own height (`SystemFont.lineHeight`) goes above the text and half below it, and the whole
/// of it between two lines when the text wraps. A line shorter than the font's only moves the text's
/// neighbours: its letters are drawn whole, never cut. Lines of a wrapped text are never closer than the
/// font's own height: SwiftUI does not bring them closer.
///
/// `roundsDown`: the line in whole points, as the WebKit of the prototype lays it out (it keeps a line
/// height in whole CSS pixels, rounded down): 16 for a text of 12 at 1,4 (16,8 on iOS), 18 for 13 at 1,4,
/// and 13 for the `normal` line of a text of 11 (13,33 on iOS). Only in the screens measured against it.
struct LineHeightMetrics: Equatable {
    /// The space added between two lines of the text.
    let lineSpacing: CGFloat
    /// The space added above the first line and below the last one; negative to take some away.
    let edgePadding: CGFloat

    init(size: CGFloat, weight: Font.Weight, lineHeight: CGFloat, displayScale: CGFloat, roundsDown: Bool = false) {
        let ownHeight = SystemFont.lineHeight(size: size, weight: weight)
        // The font's own line, as SwiftUI lays a text out: rounded up to the screen's pixels.
        let scale = max(displayScale, 1)
        let ownLine = (ownHeight * scale).rounded(.up) / scale
        // A thousandth more, so 13 / 11 × 11 is never taken for 12,999….
        let line = roundsDown ? (size * lineHeight + 0.001).rounded(.down) : size * lineHeight
        lineSpacing = max(line - ownHeight, 0)
        edgePadding = (line - ownLine) / 2
    }
}

extension Font.TextStyle {
    /// The text style whose default size is closest to `points`, so what is sized in points of the
    /// default text size (a font, an icon) grows at the same rate as that text.
    static func closest(toPoints points: CGFloat) -> Font.TextStyle {
        switch points {
        case ..<11.5: .caption2
        case ..<12.5: .caption
        case ..<14: .footnote
        case ..<15.5: .subheadline
        case ..<16.5: .callout
        case ..<18.5: .body
        case ..<21: .title3
        case ..<25: .title2
        case ..<30.5: .title
        default: .largeTitle
        }
    }
}

extension View {
    /// SF Pro at `size` points of the default text size and `weight`, scaled with Dynamic Type.
    /// `lineHeight` is the model's CSS `line-height`, for the texts that set one (`LineHeightMetrics`);
    /// without it the text takes the font's own height, the model's `normal`. `webKitLine` takes the line
    /// in whole points, rounded down, as the prototype's WebKit does (`LineHeightMetrics.roundsDown`), also
    /// for the `normal` line: only in the screens measured against the prototype since the base list.
    /// `shrink` makes the text that much smaller at the text size of the moment (`SystemFont.shrinkToFitWords`).
    @ViewBuilder
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular, lineHeight: CGFloat? = nil, webKitLine: Bool = false, shrink: CGFloat = 1) -> some View {
        if lineHeight != nil || webKitLine {
            modifier(ScaledFont(size: size, weight: weight, shrink: shrink))
                .modifier(ScaledLineHeight(size: size, weight: weight, lineHeight: lineHeight, roundsDown: webKitLine, shrink: shrink))
        } else {
            modifier(ScaledFont(size: size, weight: weight, shrink: shrink))
        }
    }
}
