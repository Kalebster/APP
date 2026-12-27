#if DEBUG
import SwiftUI

/// Temporary, only on the branch prova-1b2.
enum Probe {
    static func has(_ name: String) -> Bool { ProcessInfo.processInfo.arguments.contains(name) || env.contains(name) }
    private static let env = (try? String(contentsOfFile: "/tmp/iron-args.txt", encoding: .utf8)) ?? ""
    nonisolated(unsafe) static var draft: String?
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

/// Says when a view is a new one: its identity, as it comes, leaves and changes size class.
struct IdentityProbe: ViewModifier {
    let name: String
    @State private var id = String(UUID().uuidString.prefix(4))
    @Environment(\.horizontalSizeClass) private var horizontal
    func body(content: Content) -> some View {
        content
            .onAppear { Probe.log("janela", "\(name) \(id) aparece") }
            .onDisappear { Probe.log("janela", "\(name) \(id) sai") }
            .onChange(of: horizontal) { _, new in Probe.log("janela", "\(name) \(id) largura \(new == .regular ? "regular" : "compact")") }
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

/// Where the content rests and how much of the title went into the bar.
struct TitleProbe: ViewModifier {
    func body(content: Content) -> some View {
        content.onScrollPhaseChange { old, new, context in
            let g = context.geometry
            let hidden: CGFloat = g.contentOffset.y + g.contentInsets.top
            var line = "\(old) -> \(new) escondido \(hidden)"
            line += " topo \(g.contentInsets.top) baixo \(g.contentInsets.bottom)"
            line += " altura \(g.containerSize.height) conteudo \(g.contentSize.height)"
            Probe.log("titulo", line)
        }
    }
}
#endif
