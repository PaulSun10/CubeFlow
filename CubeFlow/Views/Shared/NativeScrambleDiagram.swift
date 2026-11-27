#if os(iOS)
import CoreGraphics
import CoreText
import Foundation
import JavaScriptCore
import SwiftUI

// Immutable copies of the canvas paths. The interpreted puzzle state remains
// the existing bundled DrawScramble implementation.
nonisolated final class NativeScrambleDiagram: @unchecked Sendable, Equatable {
    struct Paint {
        let path: CGPath
        let color: CGColor
        let stroke: (width: CGFloat, join: CGLineJoin, cap: CGLineCap)?
    }
    let width: Int
    let height: Int
    private let paints: [Paint]

    init?(_ stream: [Double]) {
        guard stream.count >= 3, let width = Int(exactly: stream[0]), let height = Int(exactly: stream[1]),
              (1...4096).contains(width), (1...4096).contains(height) else { return nil }
        self.width = width
        self.height = height
        var index = 2
        var paints: [Paint] = []
        var path = CGMutablePath()
        var colors: [Int: CGColor] = [:]
        let joins: [CGLineJoin] = [.miter, .round, .bevel]
        let caps: [CGLineCap] = [.butt, .round, .square]

        func read() -> Double? {
            guard index < stream.count, stream[index].isFinite else { return nil }
            defer { index += 1 }
            return stream[index]
        }
        func color() -> CGColor? {
            guard let value = read(), let rgb = Int(exactly: value), (0...0xFF_FF_FF).contains(rgb) else { return nil }
            if let existing = colors[rgb] { return existing }
            let c = CGColor(srgbRed: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
                            blue: Double(rgb & 255) / 255, alpha: 1)
            colors[rgb] = c
            return c
        }

        while index < stream.count {
            switch read() {
            case 0: path = CGMutablePath()
            case 1:
                guard let x = read(), let y = read() else { return nil }
                path.move(to: CGPoint(x: x, y: y))
            case 2:
                guard let x = read(), let y = read() else { return nil }
                path.addLine(to: CGPoint(x: x, y: y))
            case 3: path.closeSubpath()
            case 4:
                guard let c = color(), let closed = path.copy(), !closed.isEmpty else { return nil }
                paints.append(Paint(path: closed, color: c, stroke: nil))
            case 5, 8:
                let stretched = stream[index - 1] == 8
                guard let c = color(), let line = read(), line > 0, let j = read(), let k = read(),
                      let ji = Int(exactly: j), let ki = Int(exactly: k),
                      joins.indices.contains(ji), caps.indices.contains(ki),
                      let closed = path.copy(), !closed.isEmpty else { return nil }
                if stretched {
                    guard let ratio = read(), ratio > 0 else { return nil }
                    var normalize = CGAffineTransform(scaleX: 1, y: 1 / ratio)
                    var restore = normalize.inverted()
                    guard let unscaled = closed.copy(using: &normalize),
                          let outline = unscaled.copy(strokingWithWidth: line, lineCap: caps[ki],
                              lineJoin: joins[ji], miterLimit: 10).copy(using: &restore) else { return nil }
                    paints.append(Paint(path: outline, color: c, stroke: nil))
                } else {
                    paints.append(Paint(path: closed, color: c, stroke: (line, joins[ji], caps[ki])))
                }
            case 6:
                guard let x1 = read(), let y1 = read(), let x2 = read(), let y2 = read(),
                      let x = read(), let y = read() else { return nil }
                path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1),
                              control2: CGPoint(x: x2, y: y2))
            case 7:
                guard let x = read(), let y = read(), let rx = read(), let ry = read(),
                      rx > 0, ry > 0 else { return nil }
                path.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
            case 9:
                guard let x = read(), let y = read(), let code = read(), let size = read(),
                      let ratio = read(), let c = color(), (code == 70 || code == 85),
                      size > 0, ratio > 0 else { return nil }
                let font = CTFontCreateWithName("TimesNewRomanPSMT" as CFString, size, nil)
                var character = UniChar(code)
                var glyph = CGGlyph()
                guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1) else { return nil }
                let advance = CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, nil, 1)
                var transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -ratio, tx: x - advance / 2,
                    ty: y + ratio * (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2)
                guard let label = CTFontCreatePathForGlyph(font, glyph, &transform) else { return nil }
                paints.append(Paint(path: label, color: c, stroke: nil))
            case 10:
                guard let x = read(), let y = read(), let size = read(), size > 0,
                      let countValue = read(), let count = Int(exactly: countValue),
                      (1...2).contains(count) else { return nil }
                var chars: [UniChar] = []
                for _ in 0..<count {
                    guard let value = read(), let c = UniChar(exactly: value), (65...90).contains(c) else { return nil }
                    chars.append(c)
                }
                // Enlarge the FTO glyphs only; retain the recorded anchors and outline width.
                guard let system = CTFontCreateUIFontForLanguage(.system, size * (13.0 / 12.0), nil) else { return nil }
                let font = CTFontCreateCopyWithSymbolicTraits(system, 0, nil, .boldTrait, .boldTrait) ?? system
                var glyphs = Array(repeating: CGGlyph(0), count: count)
                guard CTFontGetGlyphsForCharacters(font, &chars, &glyphs, count) else { return nil }
                var advances = Array(repeating: CGSize.zero, count: count)
                let width = CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, &advances, count)
                let outline = CGMutablePath()
                var baselineX = x - width / 2
                for index in glyphs.indices {
                    var transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -1,
                        tx: baselineX, ty: y + CTFontGetCapHeight(font) / 2)
                    if let glyph = CTFontCreatePathForGlyph(font, glyphs[index], &transform) { outline.addPath(glyph) }
                    baselineX += advances[index].width
                }
                guard let label = outline.copy() else { return nil }
                paints.append(Paint(path: label, color: CGColor(gray: 0, alpha: 1), stroke: (size / 5, .round, .round)))
                paints.append(Paint(path: label, color: CGColor(gray: 1, alpha: 1), stroke: nil))
            default: return nil
            }
        }
        guard !paints.isEmpty else { return nil }
        self.paints = paints
    }

    func draw(in context: CGContext) {
        for paint in paints {
            context.addPath(paint.path)
            if let stroke = paint.stroke {
                context.setStrokeColor(paint.color)
                context.setLineWidth(stroke.width)
                context.setLineJoin(stroke.join)
                context.setLineCap(stroke.cap)
                context.setMiterLimit(10)
                context.strokePath()
            } else {
                context.setFillColor(paint.color)
                context.fillPath()
            }
        }
    }

    static func == (lhs: NativeScrambleDiagram, rhs: NativeScrambleDiagram) -> Bool { lhs === rhs }

    #if DEBUG
    var fillColors: [Int] {
        paints.compactMap { paint in
            guard paint.stroke == nil, let components = paint.color.components, components.count == 4 else { return nil }
            return components.prefix(3).reduce(0) { ($0 << 8) | Int(($1 * 255).rounded()) }
        }
    }

    #endif

    func rasterize() -> CGImage? {
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        draw(in: context)
        return context.makeImage()
    }
}

nonisolated enum NativeScrambleDiagramRenderer {
    private static let queue = DispatchQueue(label: "CubeFlow.diagram-vector", qos: .userInitiated)
    private static let interpreter = Interpreter()

    static func supports(_ puzzleKey: String) -> Bool {
        switch puzzleKey {
        case "111", "222", "333", "444", "555", "666", "777", "888", "999",
             "clk", "squareone", "skewb", "pyraminx", "megaminx", "fto": true
        default: false
        }
    }

    static func prepare(puzzleKey: String, scramble: String, colorScheme: String, strokeScale: Double,
                        size: CGSize = CGSize(width: 720, height: 540), scale: CGFloat) async -> NativeScrambleDiagram? {
        guard supports(puzzleKey), size.width.isFinite, size.height.isFinite,
              size.width >= 1, size.height >= 1, scale >= 1,
              size.width * scale <= 4096, size.height * scale <= 4096 else { return nil }
        let request = RenderRequest()
        return await withTaskCancellationHandler(operation: {
            await withCheckedContinuation { continuation in
                queue.async {
                    let result = request.isCancelled ? nil
                        : interpreter.render(puzzleKey, scramble, colorScheme, strokeScale, size, scale)
                    continuation.resume(returning: request.isCancelled ? nil : result)
                }
            }
        }, onCancel: { request.cancel() })
    }

    private final class RenderRequest: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false

        var isCancelled: Bool { lock.withLock { cancelled } }
        func cancel() { lock.withLock { cancelled = true } }
    }

    // One queue owns both the JavaScript VM and all mutable module caches.
    private final class Interpreter: @unchecked Sendable {
        private var context: JSContext?
        private var record: JSValue?

        private func load() -> JSContext? {
            if let context { return context }
            guard !ScrambleDiagramResources.vectorCanvas.isEmpty, let context = JSContext() else { return nil }
            context.evaluateScript(ScrambleDiagramResources.vectorCanvas)
            guard let define = context.objectForKeyedSubscript("define"), !define.isUndefined else { return nil }
            for name in ScrambleDiagramResources.moduleNames {
                guard let source = ScrambleDiagramResources.source(for: name), !source.isEmpty else { return nil }
                define.call(withArguments: [name, source])
                guard context.exception == nil else { return nil }
            }
            guard let record = context.objectForKeyedSubscript("record"), !record.isUndefined else { return nil }
            self.context = context
            self.record = record
            return context
        }

        func render(_ puzzleKey: String, _ scramble: String, _ colorScheme: String, _ strokeScale: Double,
                    _ size: CGSize, _ scale: CGFloat) -> NativeScrambleDiagram? {
            guard let context = load() else { return nil }
            context.exception = nil
            let args: [Any] = [puzzleKey, scramble, colorScheme, strokeScale, size.width, size.height, scale]
            guard let json = record?.call(withArguments: args)?.toString(), context.exception == nil,
                  let geometry = try? JSONDecoder().decode([Double].self, from: Data(json.utf8)) else { return nil }
            return NativeScrambleDiagram(geometry)
        }
    }
}

struct NativeScrambleDiagramCanvas: View {
    let diagram: NativeScrambleDiagram

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let scale = min(size.width / CGFloat(diagram.width), size.height / CGFloat(diagram.height))
            let x = (size.width - CGFloat(diagram.width) * scale) / 2
            let y = (size.height - CGFloat(diagram.height) * scale) / 2
            context.withCGContext { canvas in
                canvas.saveGState()
                canvas.translateBy(x: x, y: y)
                canvas.scaleBy(x: scale, y: scale)
                diagram.draw(in: canvas)
                canvas.restoreGState()
            }
        }
    }
}
#endif
