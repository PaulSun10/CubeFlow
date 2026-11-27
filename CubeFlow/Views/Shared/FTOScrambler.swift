import Foundation
import JavaScriptCore

nonisolated enum FTOScrambler {
    // The historical sticker replay is independent of the Rust solver.
    private final class StateInterpreter: @unchecked Sendable {
        private var context: JSContext?

        func exports() -> JSValue? {
            if context == nil, let source, let vm = JSContext() {
                vm.evaluateScript("var module={exports:{}};" + source)
                guard vm.exception == nil else { return nil }
                context = vm
            }
            context?.exception = nil
            return context?.objectForKeyedSubscript("module")?.objectForKeyedSubscript("exports")
        }

        func facelets(_ notation: String) -> [Int]? {
            let values = exports()?.objectForKeyedSubscript("state")?.call(withArguments: [notation])?.toArray() as? [Int]
            return context?.exception == nil && values?.count == 72 ? values : nil
        }
    }

    private static let source: String? = {
        guard let url = Bundle.main.url(forResource: "fto_state", withExtension: "js", subdirectory: "Resources/DrawScramble")
                ?? Bundle.main.url(forResource: "fto_state", withExtension: "js", subdirectory: "DrawScramble")
                ?? Bundle.main.url(forResource: "fto_state", withExtension: "js") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }()
    private static let stateQueue = DispatchQueue(label: "CubeFlow.fto-state", qos: .userInitiated)
    private static let stateInterpreter = StateInterpreter()

    #if os(iOS)
    private static let pool = makePool()

    private static func makePool() -> FTOGenerationPool {
        FTOGenerationPool { _ in RustScrambler.scramble(for: .fto) }
    }
    static func prewarm() { pool.prewarm() }
    static func scramble() -> String? { pool.take() }

    #if DEBUG
    static var debugReserveCount: Int { pool.count }
    static func debugColdPool() -> FTOGenerationPool { makePool() }
    #endif
    #endif

    static func facelets(after notation: String) -> [Int]? {
        guard isValidNotation(notation) else { return nil }
        return stateQueue.sync { stateInterpreter.facelets(notation) }
    }

    static func isValidNotation(_ notation: String) -> Bool {
        notation.split(whereSeparator: { $0.isWhitespace }).allSatisfy {
            $0.range(of: "^(U|F|BR|BL|D|B|R|L)('?|2)$", options: .regularExpression) != nil
        }
    }
}
