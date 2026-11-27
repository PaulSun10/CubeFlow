#if os(iOS)
import XCTest
@testable import CubeFlow

@MainActor final class DiagramScriptCacheTests: XCTestCase {
    func testBundledSourcesAreAvailableAndRepeatedReadsReuseImmutableSources() throws {
        let names = ScrambleDiagramResources.moduleNames
        XCTAssertEqual(names.count, 11)
        for name in ["main", "mathlib", "raster_geometry", "fto_state", "cubes/fto", "cubes/nnn", "cubes/clk", "cubes/megaminx", "cubes/pyraminx", "cubes/skewb", "cubes/squareone"] {
            let source = try XCTUnwrap(ScrambleDiagramResources.source(for: name))
            XCTAssertFalse(source.isEmpty, name)
            XCTAssertEqual(ScrambleDiagramResources.source(for: name), source)
        }
        XCTAssertFalse(ScrambleDiagramResources.vectorCanvas.isEmpty)
    }
    func testPreparationCanBeSharedFromBackgroundWithoutChangingSources() async {
        let first = ScrambleDiagramResources.moduleNames.map(ScrambleDiagramResources.source)
        let other = await Task.detached {
            ScrambleDiagramResources.prewarm()
            return ScrambleDiagramResources.moduleNames.map(ScrambleDiagramResources.source)
        }.value
        XCTAssertEqual(first, other)
    }
}
#endif
