#if os(iOS) && DEBUG
import XCTest
import UIKit
@testable import CubeFlow

@MainActor final class NativeScrambleDiagramTests: XCTestCase {
    func testNativePuzzleFixturesExportTheSameGeometryAndRejectStaleIdentity() async throws {
        let fixtures: [(String, String)] = [
            ("222", "R U R'"), ("333", "R' U' F R U2 B' R' U' F"),
            ("444", "Rw U Fw2 3Rw U2 D2 B' x"),
            ("555", "3Rw Fw' R2 Dw Uw2 z U2"), ("666", "3Rw 3Fw2 R' Dw Uw2 x U2"),
            ("777", "4Rw 3Fw2 R' Dw 3Uw2 x U2"), ("fto", "U BL' F R BR D' L B"),
            ("clk", "UR3+ DR4- y2 ALL5+ UR DL"), ("clk", "UR DL"),
            ("squareone", "(1,0) / (3,-3) /"),
            ("skewb", "R U B' L"), ("pyraminx", "R U L' r b'"), ("megaminx", "R++ D-- U")
        ]
        for (key, scramble) in fixtures {
            let prepared = await NativeScrambleDiagramRenderer.prepare(
                puzzleKey: key, scramble: scramble, colorScheme: "default", strokeScale: 1, scale: 2)
            let vector = try XCTUnwrap(prepared, key)
            let raster = try XCTUnwrap(vector.rasterize(), key)
            XCTAssertFalse(vector.fillColors.isEmpty, key)
            let exported = try await ScrambleDiagramImageRenderer.render(
                puzzleKey: key, scramble: scramble, colorScheme: "default", strokeScale: 1)
            let exportRaster = try XCTUnwrap(exported.cgImage, key)
            XCTAssertEqual(exportRaster.width, raster.width, key)
            XCTAssertEqual(exportRaster.height, raster.height, key)
            XCTAssertEqual(try pixels(exportRaster), try pixels(raster), key)
            let other = await NativeScrambleDiagramRenderer.prepare(
                puzzleKey: key, scramble: "", colorScheme: "default", strokeScale: 1, scale: 2)
            XCTAssertNotEqual(try pixels(exportRaster), try pixels(XCTUnwrap(other?.rasterize())), key)
        }
    }

    private func pixels(_ image: CGImage) throws -> Data {
        try XCTUnwrap(image.dataProvider?.data) as Data
    }

    func testIndependentFTOTargetFixturesChooseTheCorrect72FillColors() async throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        let data = try String(contentsOf: fixtures.appendingPathComponent("fto-rust-replay.tsv"), encoding: .utf8)
        let colors = [0xffffff, 0x44ee00, 0xaaaaaa, 0xff8000, 0xf4f400, 0x2266ff, 0xff0000, 0x8800dd]
        let rows = data.split(whereSeparator: \.isNewline)
        XCTAssertEqual(rows.count, 27)
        for row in rows {
            let columns = row.split(separator: "\t")
            XCTAssertEqual(columns.count, 3)
            let independent = try XCTUnwrap(FTOScrambler.facelets(after: String(columns[1])))
            let prepared = await NativeScrambleDiagramRenderer.prepare(
                puzzleKey: "fto", scramble: String(columns[2]), colorScheme: "default", strokeScale: 1,
                size: CGSize(width: 171, height: 175), scale: 2)
            let image = try XCTUnwrap(prepared)
            XCTAssertGreaterThan(Double(image.width) / Double(image.height), 2)
            XCTAssertEqual(image.fillColors, independent.map { colors[$0] }, "seed \(columns[0])")
        }
    }

}
#endif
