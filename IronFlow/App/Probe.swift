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

/// "Novo treino" opened from elsewhere: from the stack of the tab ("-pilha") or from the tabs ("-raiz").
@MainActor @Observable
final class ProbeSheet {
    static let shared = ProbeSheet()
    var isCreating = false
}

struct ProbeSheetHost: ViewModifier {
    let option: String
    @Bindable private var shared = ProbeSheet.shared
    init(option: String) { self.option = option }
    func body(content: Content) -> some View {
        if Probe.has(option) {
            content.sheet(isPresented: $shared.isCreating) {
                WorkoutNameSheet(title: "Novo treino", saveTitle: "Criar treino") { _ in }
            }
        } else {
            content
        }
    }
}

struct CompactProbe: ViewModifier {
    let option: String
    func body(content: Content) -> some View {
        if Probe.has(option) { content.environment(\.horizontalSizeClass, .compact) } else { content }
    }
}

/// The three ways to push a screen: by presence, by the item, or none.
struct ItemDestinationProbe<Item: Hashable, Destination: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let destination: (Item) -> Destination
    func body(content: Content) -> some View {
        if Probe.has("-destino-so-for") {
            content
        } else if Probe.has("-destino-bool") {
            content.navigationDestination(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } })) {
                if let item { destination(item) }
            }
        } else {
            content.navigationDestination(item: $item, destination: destination)
        }
    }
}

struct ValueDestinationProbe<Value: Hashable, Destination: View>: ViewModifier {
    let type: Value.Type
    @ViewBuilder let destination: (Value) -> Destination
    func body(content: Content) -> some View {
        if Probe.has("-destino-bool") || Probe.has("-destino-so-item") {
            content
        } else {
            content.navigationDestination(for: type, destination: destination)
        }
    }
}

struct ProbeID: ViewModifier {
    let name: String
    func body(content: Content) -> some View {
        if Probe.has("-com-id") { content.id(name) } else { content }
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
