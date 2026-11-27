import Foundation
import XCTest
@testable import CubeFlow

final class FTOSearchEquivalenceTests: XCTestCase {
    private var fixtures: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
    }

    func testHistoricalSearchTargetsStillReplayExactly() throws {
        let data = try Data(contentsOf: fixtures.appendingPathComponent("fto-search-baseline.json"))
        let vectors = try JSONDecoder().decode(Corpus.self, from: data).vectors
        XCTAssertFalse(vectors.isEmpty)
        for expected in vectors {
            XCTAssertEqual(FTOScrambler.facelets(after: expected.scramble), expected.state, "seed \(expected.seed)")
            let inverse = expected.scramble.split(whereSeparator: \.isWhitespace).reversed().map { token in
                token.hasSuffix("'") || token.hasSuffix("2") ? String(token.dropLast()) : String(token) + "'"
            }.joined(separator: " ")
            XCTAssertEqual(FTOScrambler.facelets(after: expected.scramble + " " + inverse), (0..<72).map { $0 / 9 })
        }
    }

    func testUpstreamSolutionsReproduceTargetsInIndependentStickerEngine() throws {
        let contents = try String(contentsOf: fixtures.appendingPathComponent("fto-rust-replay.tsv"), encoding: .utf8)
        let rows = contents.split(whereSeparator: \.isNewline)
        XCTAssertEqual(rows.count, 27)
        for row in rows {
            let columns = row.split(separator: "\t")
            guard columns.count == 3 else { return XCTFail("Malformed FTO differential fixture") }
            let target = try XCTUnwrap(FTOScrambler.facelets(after: String(columns[1])))
            let generated = try XCTUnwrap(FTOScrambler.facelets(after: String(columns[2])))
            XCTAssertEqual(target, generated, "seed \(columns[0])")
        }
    }

    nonisolated private struct Corpus: Decodable { let vectors: [Vector] }
    nonisolated private struct Vector: Decodable {
        let seed: UInt32
        let scramble: String
        let state: [Int]
    }
}
