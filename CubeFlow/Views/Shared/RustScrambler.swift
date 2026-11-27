#if os(iOS)
import Foundation

nonisolated enum RustScramblePuzzle: UInt32, CaseIterable {
    // Matches the explicit PUZZLES array in the C ABI implementation.
    case two = 0, three = 1, four = 2, five = 3, six = 4, seven = 5
    case sq1 = 6, mega = 7, pyra = 8, clock = 9, skewb = 10
    case threeFM = 11, threeNI = 12, fourNI = 13, fiveNI = 14, fto = 15
}

nonisolated enum RustScrambler {
    static func scramble(for puzzle: RustScramblePuzzle) -> String? {
        scramble(for: puzzle) { id in
            guard let bytes = cubeflow_scramble_generate(id) else { return nil }
            defer { cubeflow_scramble_free(bytes) }
            return String(validatingUTF8: bytes)
        }
    }

    // No fallback or cross-puzzle probing on a failed native request.
    static func scramble(for puzzle: RustScramblePuzzle, using generate: (UInt32) -> String?) -> String? {
        guard let result = generate(puzzle.rawValue),
              !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        switch puzzle {
        case .fto:
            return FTOScrambler.isValidNotation(result) ? result : nil
        case .threeFM, .two, .three, .four, .five, .six, .seven, .threeNI, .fourNI, .fiveNI:
            return result.split(whereSeparator: \.isWhitespace).allSatisfy {
                $0.range(of: #"^(?:[234]?[URFDLB]w?|[xyz])(?:2|')?$"#, options: .regularExpression) != nil
            } ? result : nil
        case .sq1:
            return SquareOneNotation.steps(result) != nil ? result : nil
        case .mega:
            return validate(result, tokens: ["R++", "R--", "D++", "D--", "U", "U'"])
        case .pyra:
            return validate(result, tokens: ["R", "R'", "L", "L'", "U", "U'", "B", "B'",
                                            "r", "r'", "l", "l'", "u", "u'", "b", "b'"])
        case .skewb:
            return validate(result, tokens: ["R", "R'", "L", "L'", "U", "U'", "B", "B'"])
        case .clock:
            // New generated scrambles have dial turns only. The historical
            // diagram parser still handles terminal pins on stored scrambles.
            let tokens = result.split(whereSeparator: \.isWhitespace)
            let axes = ["UR", "DR", "DL", "UL", "U", "R", "D", "L", "ALL", "y2", "U", "R", "D", "L", "ALL"]
            guard tokens.count == axes.count else { return nil }
            return zip(tokens, axes).allSatisfy { token, axis in
                axis == "y2" ? token == "y2" :
                    token.range(of: "^\(axis)[0-6][+-]$", options: .regularExpression) != nil
            } ? result : nil
        }
    }

    private static func validate(_ result: String, tokens: Set<Substring>) -> String? {
        result.split(whereSeparator: \.isWhitespace).allSatisfy(tokens.contains) ? result : nil
    }
}
#endif
