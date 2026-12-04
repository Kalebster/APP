import SwiftUI

/// The top of the session screen, kept in place while the sets scroll: minimize, the workout's name
/// with its clock and the load lifted, the ⋯ (which opens "Opções do treino") and "Concluir"; then the
/// progress bar with the sets done and the current exercise.
///
/// Like the system's bars, the session screen keeps it from growing past the first accessibility text
/// size; a long press on a button shows it larger (Large Content Viewer).
struct SessionHeader: View {
    let name: String
    let startedAt: Date
    let volumeKg: Double
    let progress: SessionProgress
    let onMinimize: @MainActor () -> Void
    /// Opens "Opções do treino".
    let onOptions: @MainActor () -> Void
    let onFinish: @MainActor () -> Void

    @ScaledMetric(relativeTo: .body) private var buttonSide: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Side by side when they fit; with the largest text sizes the name goes below the buttons.
            // The two glass buttons in one container, which draws them together.
            GlassEffectContainer {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 8) {
                        minimizeButton
                        titles
                        Spacer(minLength: 4)
                        moreMenu
                        finishButton
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            minimizeButton
                            Spacer(minLength: 4)
                            moreMenu
                            finishButton
                        }
                        titles
                    }
                }
            }
            progressView
        }
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(Theme.Colors.screenBackground, ignoresSafeAreaEdges: .top)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: name)
                .scaledFont(20, weight: .heavy, lineHeight: 1.05)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("session.name")
            HStack(spacing: 8) {
                TimelineView(.periodic(from: AppClock.realDate(of: startedAt), by: 1)) { timeline in
                    Label {
                        Text(verbatim: SessionFormatting.elapsedText(from: startedAt, to: AppClock.date(atReal: timeline.date)))
                    } icon: {
                        AppIcon(.clock, size: 12)
                    }
                    .labelStyle(TightLabelStyle())
                    .scaledFont(11, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.brightText)
                }
                .accessibilityIdentifier("session.elapsed")
                Text(verbatim: SessionFormatting.volumeText(volumeKg))
                    .scaledFont(10)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .accessibilityIdentifier("session.volume")
            }
        }
    }

    private var progressView: some View {
        VStack(spacing: 6) {
            Capsule()
                .fill(Theme.Colors.ringTrack)
                .frame(height: 4)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: proxy.size.width * progress.fraction)
                    }
                }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: progress.setsText)
                Spacer(minLength: 8)
                if let exerciseText = progress.exerciseText {
                    Text(verbatim: exerciseText)
                        .multilineTextAlignment(.trailing)
                }
            }
            .scaledFont(10)
            .foregroundStyle(Theme.Colors.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [progress.setsText, progress.exerciseText].compactMap { $0 }.joined(separator: ", ")))
        .accessibilityIdentifier("session.progress")
    }

    /// A round 32-point button of glass; it answers on 44 points.
    private func roundButton(_ icon: ImageResource, color: Color) -> some View {
        AppIcon(icon, size: 16)
            .foregroundStyle(color)
            .frame(width: buttonSide, height: buttonSide)
            .glassEffect(.regular.interactive(), in: Circle())
            .frame(width: max(44, buttonSide), height: max(44, buttonSide))
            .contentShape(Rectangle())
    }

    /// What a 32-point control answers on around it, without taking that room in the layout.
    private var touchExtra: CGFloat {
        max(0, 44 - buttonSide) / 2
    }

    private var minimizeButton: some View {
        Button(action: onMinimize) {
            roundButton(.chevronDown, color: Theme.Colors.brightText)
        }
        .buttonStyle(.plain)
        .padding(-touchExtra)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(Text("Minimizar"))
        .accessibilityIdentifier("session.minimize")
    }

    private var moreMenu: some View {
        Button(action: onOptions) {
            roundButton(.more, color: Theme.Colors.mediumText)
        }
        .buttonStyle(.plain)
        .padding(-touchExtra)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(Text("Mais opções do treino"))
        .accessibilityIdentifier("session.more")
    }

    private var finishButton: some View {
        Button(action: onFinish) {
            Text("Concluir")
                .scaledFont(12, weight: .bold)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .lineLimit(1)
                .padding(.horizontal, 13)
                .frame(minHeight: buttonSide)
                .background(Theme.Colors.primaryButton, in: Capsule())
                .padding(.vertical, touchExtra)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -touchExtra)
        .fixedSize()
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("session.finish")
    }
}
