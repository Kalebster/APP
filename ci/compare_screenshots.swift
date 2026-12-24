// Compares the screenshots of a CI job with those of the last main, and draws each screen that changed in
// three parts: before (main), now, and the reference of the prototype when there is one. Built and run by
// ci/compare-screenshots.sh in each interface test job; it needs nothing but macOS and is not part of the app.
//
// A pixel counts when one of its colors differs by more than 24 of 255, and a screen changed when more than 20
// of its pixels count. The status bar and what changes by itself (the times of the session and of the rest, a
// blinking cursor) are left out: ci/comparison-masks.json says where. It only reports: it never fails the job
// for a screen that changed.
//
// Usage: compare-screenshots <new folder> <main folder> <references folder> <masks.json> <output folder> <title of main>

import AppKit
import ImageIO
import UniformTypeIdentifiers

private struct Failure: Error, CustomStringConvertible {
    let description: String
}

/// ci/comparison-masks.json, in points.
private struct Settings: Decodable {
    struct Mask: Decodable {
        let screens: String
        let x: [Double]
        let fromTop: [Double]?
        let fromBottom: [Double]?
    }

    let statusBars: [String: Double]
    let masks: [Mask]
    let scrolls: [String]
}

/// One screen in comparison.json, which ci/screenshots.py reads.
private struct Screen: Encodable {
    enum State: String, Encodable {
        case same = "igual"
        case changed = "mudou"
        case new = "nova"
        case scrolls = "rolagem"
    }

    let name: String
    let state: State
    var areas: [String] = []
    var hasReference = false
}

private struct Picture {
    let image: CGImage
    let bytes: [UInt8]
    var width: Int { image.width }
    var height: Int { image.height }
    /// Pixels in a point: 2 on the iPhone SE (750 pixels wide), 3 on every other.
    var scale: Int { image.width <= 828 ? 2 : 3 }
    /// Points, "402x874": the iPhone 13 mini draws 1125 × 2436 pixels and its screenshots have 1124.
    var size: String { "\(Int((Double(width) / Double(scale)).rounded()))x\(height / scale)" }

    init(_ url: URL) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw Failure(description: "could not read \(url.lastPathComponent)")
        }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw Failure(description: "could not draw \(url.lastPathComponent)") }
        self.image = image
        self.bytes = bytes
    }
}

/// A group of rows that changed, with the columns they span, in pixels from the top left corner.
private struct Area {
    var rows: ClosedRange<Int>
    var columns: ClosedRange<Int>
}

private let colorTolerance = 24
private let pixelTolerance = 20
/// Rows that changed this close, in points, are one area.
private let areaGap = 4

/// "22-home" from "22-home_0_<id>.png", and "1-home" from "1-tab.home_0_<id>.root.png".
private func screenName(_ file: String) -> String {
    var name = file
    if name.hasSuffix(".png") { name.removeLast(4) }
    if let tab = name.firstMatch(of: #/^(\d+)-tab\.([a-z]+)_.*$/#) {
        return "\(tab.1)-\(tab.2)"
    }
    return name.replacing(#/_\d+_[0-9A-Fa-f-]{36}/#, with: "")
}

/// The images of a folder by the name of their screen; only those of the app's screens, which start with a
/// number (a failed test leaves others).
private func screenshots(in folder: URL) throws -> [String: URL] {
    guard FileManager.default.fileExists(atPath: folder.path) else { return [:] }
    var found: [String: URL] = [:]
    for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where file.pathExtension == "png" {
        let name = screenName(file.lastPathComponent)
        if name.firstMatch(of: #/^\d+-/#) != nil { found[name] = file }
    }
    return found
}

private func matches(_ name: String, _ pattern: String) -> Bool {
    name.range(of: pattern, options: .regularExpression) != nil
}

/// What is not compared on a screen, in pixels: (columns, rows).
private func maskedAreas(_ name: String, of picture: Picture, settings: Settings) -> [(Range<Int>, Range<Int>)] {
    let scale = Double(picture.scale)
    let top = settings.statusBars[picture.size] ?? 62
    let bottom = Double(picture.height) / scale
    func pixels(_ from: Double, _ to: Double, limit: Int) -> Range<Int> {
        let start = min(max(Int(from * scale), 0), limit)
        return start..<max(start, min(Int((to * scale).rounded(.up)), limit))
    }
    var areas = [(0..<picture.width, pixels(0, top, limit: picture.height))]
    for mask in settings.masks where matches(name, mask.screens) {
        let rows: Range<Int>
        if let y = mask.fromTop {
            rows = pixels(top + y[0], top + y[1], limit: picture.height)
        } else if let y = mask.fromBottom {
            rows = pixels(bottom - y[0], bottom - y[1], limit: picture.height)
        } else {
            continue
        }
        areas.append((pixels(mask.x[0], mask.x[1], limit: picture.width), rows))
    }
    return areas
}

/// Where two pictures of the same size differ, leaving `masked` out; empty when they are the same screen.
private func changedAreas(_ old: Picture, _ new: Picture, masked: [(Range<Int>, Range<Int>)]) -> [Area] {
    let width = new.width
    var rows: [(row: Int, first: Int, last: Int)] = []
    var changedPixels = 0
    old.bytes.withUnsafeBufferPointer { before in
        new.bytes.withUnsafeBufferPointer { after in
            for row in 0..<new.height {
                let hidden = masked.filter { $0.1.contains(row) }.map { $0.0 }
                if hidden.contains(where: { $0.count == width }) { continue }
                var first = -1, last = -1
                let start = row * width * 4
                for column in 0..<width {
                    let index = start + column * 4
                    let difference = max(
                        abs(Int(before[index]) - Int(after[index])),
                        abs(Int(before[index + 1]) - Int(after[index + 1])),
                        abs(Int(before[index + 2]) - Int(after[index + 2]))
                    )
                    if difference > colorTolerance, !hidden.contains(where: { $0.contains(column) }) {
                        if first < 0 { first = column }
                        last = column
                        changedPixels += 1
                    }
                }
                if first >= 0 { rows.append((row, first, last)) }
            }
        }
    }
    guard changedPixels > pixelTolerance else { return [] }
    var areas: [Area] = []
    for (row, first, last) in rows {
        if let area = areas.last, row - area.rows.upperBound <= areaGap * new.scale {
            areas[areas.count - 1] = Area(
                rows: area.rows.lowerBound...row,
                columns: min(area.columns.lowerBound, first)...max(area.columns.upperBound, last)
            )
        } else {
            areas.append(Area(rows: row...row, columns: first...last))
        }
    }
    return areas
}

/// The three parts side by side, at half the size of the screenshots, each with its title; beside each part, a
/// pink line at the rows that changed.
private func draw(_ parts: [(title: String, picture: Picture?)], areas: [Area], size: CGSize, to url: URL) throws {
    let scale = 0.5
    let part = CGSize(width: size.width * scale, height: size.height * scale)
    let gutter = 28.0, header = 44.0
    let width = Int(Double(parts.count) * (part.width + gutter) + gutter), height = Int(part.height + header + gutter)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { throw Failure(description: "could not make \(url.lastPathComponent)") }
    context.interpolationQuality = .high
    context.setFillColor(CGColor(srgbRed: 0.2, green: 0.2, blue: 0.22, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    func write(_ text: String, x: Double, y: Double) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        context.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes)), context)
    }

    // The origin of the context is its bottom left corner.
    for (index, entry) in parts.enumerated() {
        let x = gutter + Double(index) * (part.width + gutter)
        write(entry.title, x: x, y: Double(height) - 30)
        let frame = CGRect(x: x, y: gutter, width: part.width, height: part.height)
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        context.fill(frame)
        if let picture = entry.picture {
            let fitted = CGSize(width: Double(picture.width) * scale, height: Double(picture.height) * scale)
            context.saveGState()
            context.clip(to: frame)
            context.draw(picture.image, in: CGRect(x: x, y: frame.maxY - fitted.height, width: fitted.width, height: fitted.height))
            context.restoreGState()
        }
        context.setFillColor(CGColor(srgbRed: 1, green: 0.2, blue: 0.6, alpha: 1))
        for area in areas {
            let top = Double(area.rows.lowerBound) * scale, bottom = Double(area.rows.upperBound + 1) * scale
            context.fill(CGRect(x: x - 10, y: frame.maxY - bottom, width: 5, height: max(bottom - top, 2)))
        }
    }
    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw Failure(description: "could not make \(url.lastPathComponent)")
    }
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw Failure(description: "could not write \(url.lastPathComponent)") }
}

@main
enum CompareScreenshots {
    static func main() {
        do {
            try run()
        } catch {
            print("::error::\(error)")
            exit(1)
        }
    }

    private static func run() throws {
        let arguments = CommandLine.arguments
        guard arguments.count == 7 else {
            throw Failure(description: "usage: compare-screenshots <new> <main> <references> <masks.json> <output> <title of main>")
        }
        let folders = arguments[1...3].map { URL(fileURLWithPath: $0) }
        let settings = try JSONDecoder().decode(Settings.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[4])))
        let output = URL(fileURLWithPath: arguments[5])
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let new = try screenshots(in: folders[0]), old = try screenshots(in: folders[1]), references = try screenshots(in: folders[2])
        var screens: [Screen] = []
        for name in new.keys.sorted(by: { $0.compare($1, options: .numeric) == .orderedAscending }) {
            // Each screen in its own pool, so the images of one are gone before the next.
            try autoreleasepool {
                guard let file = new[name] else { return }
                let after = try Picture(file)
                let before = try old[name].map(Picture.init)
                var areas: [Area] = []
                if let before {
                    if before.width == after.width, before.height == after.height {
                        areas = changedAreas(before, after, masked: maskedAreas(name, of: after, settings: settings))
                    } else {
                        areas = [Area(rows: 0...(after.height - 1), columns: 0...(after.width - 1))]
                    }
                    if areas.isEmpty {
                        screens.append(Screen(name: name, state: .same))
                        return
                    }
                }
                let state: Screen.State = before == nil ? .new : settings.scrolls.contains { matches(name, $0) } ? .scrolls : .changed
                // The screens of iOS 26 ("22-home-ios26") have the reference of the same screen.
                let referenceName = name.hasSuffix("-ios26") ? String(name.dropLast("-ios26".count)) : name
                let reference = try references[referenceName].map(Picture.init)
                try draw(
                    [
                        (before == nil ? "Antes: não existia" : "Antes: \(arguments[6])", before),
                        ("Agora", after),
                        (reference == nil ? "Protótipo: sem referência" : "Protótipo", reference),
                    ],
                    areas: areas, size: CGSize(width: after.width, height: after.height),
                    to: output.appendingPathComponent("\(name).jpg")
                )
                let scale = after.scale
                screens.append(Screen(
                    name: name, state: state,
                    areas: areas.map {
                        "y \($0.rows.lowerBound / scale)–\($0.rows.upperBound / scale), x \($0.columns.lowerBound / scale)–\($0.columns.upperBound / scale)"
                    },
                    hasReference: reference != nil
                ))
            }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(screens).write(to: output.appendingPathComponent("comparison.json"))
        print("\(screens.count) screens compared, \(screens.filter { $0.state == .changed }.count) changed, \(screens.filter { $0.state == .new }.count) new.")
    }
}
