#if DEBUG
import SwiftUI

/// Temporary, only on the branch prova-1b2.
enum Probe {
    static func has(_ name: String) -> Bool { ProcessInfo.processInfo.arguments.contains(name) || env.contains(name) }
    private static let env = (try? String(contentsOfFile: "/tmp/iron-args.txt", encoding: .utf8)) ?? ""
    static func log(_ file: String, _ line: String) {
        let text = String(format: "%.2f ", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)) + line + "\n"
        let url = URL(fileURLWithPath: "/tmp/iron-\(file).txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile(); handle.write(Data(text.utf8)); try? handle.close()
        } else {
            try? Data(text.utf8).write(to: url)
        }
    }
}

struct WindowProbe: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                let line: String = Self.line(proxy.size, proxy.safeAreaInsets, horizontal, vertical)
                Color.clear.onChange(of: line, initial: true) { _, new in Probe.log("janela", new) }
            }
        }
    }
}

extension WindowProbe {
    static func line(_ size: CGSize, _ area: EdgeInsets, _ horizontal: UserInterfaceSizeClass?, _ vertical: UserInterfaceSizeClass?) -> String {
        var line = "janela \(size.width)x\(size.height)"
        line += " topo \(area.top) esquerda \(area.leading)"
        line += " baixo \(area.bottom) direita \(area.trailing)"
        line += horizontal == .regular ? " h=regular" : " h=compact"
        line += vertical == .regular ? " v=regular" : " v=compact"
        return line
    }
}

/// The large title left halfway by the keyboard: candidates to finish its way.
struct TitleProbe: ViewModifier {
    @State private var position = ScrollPosition()
    @State private var phase = ScrollPhase.idle
    @State private var whole: CGFloat = 0
    struct Now: Equatable { var top: CGFloat; var offset: CGFloat; var bottom: CGFloat; var height: CGFloat; var content: CGFloat }

    func body(content: Content) -> some View {
        if Probe.has("-probe-titulo-nada") {
            content
        } else {
            content
                .scrollPosition($position)
                .onScrollPhaseChange { old, new in
                    phase = new
                    Probe.log("titulo", "fase \(old) -> \(new)")
                }
                .onScrollGeometryChange(for: Now.self) { g in
                    Now(top: g.contentInsets.top, offset: g.contentOffset.y, bottom: g.contentInsets.bottom, height: g.containerSize.height, content: g.contentSize.height)
                } action: { old, new in
                    Probe.log("titulo", "topo \(new.top) deslocamento \(new.offset) baixo \(new.bottom) altura \(new.height) conteudo \(new.content) fase \(phase)")
                    whole = max(whole, new.top)
                    let hidden = whole - new.top
                    guard phase == .idle, hidden > 1, hidden < 51 else { return }
                    if Probe.has("-probe-titulo-a") {
                        Probe.log("titulo", "A: faltam \(52 - hidden)")
                        position.scrollTo(y: 52 - hidden)
                    } else if Probe.has("-probe-titulo-b") {
                        Task { @MainActor in
                            Probe.log("titulo", "B: faltam \(52 - hidden)")
                            withAnimation(.default) { position.scrollTo(y: 52 - hidden) }
                        }
                    }
                }
        }
    }
}
#endif
