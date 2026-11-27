# Native Timer Scramble Diagrams

## Decision

Use native Core Graphics paths in a SwiftUI Canvas for prepared iPhone Timer Cards diagrams for 2x2 through 7x7 and FTO, including cube variants that already use those keys. The existing bundled JavaScript still parses notation and computes puzzle state in both backends. The new JavaScriptCore canvas records the same fills and grid strokes; it does not implement moves or solve a puzzle. The ABI and generator are unchanged. This avoids the cost of creating a WKWebView, running a full document, moving a base64 PNG into Swift, and encoding it again for these Timer snapshots.

The JavaScript VM is owned by one bounded serial worker, initialized on first use. It retains the loaded module functions, not a history of scrambles. Core Graphics paths are copied, immutable, and passed to the presentation owner before publication. Canvas fits the prepared bounds into the same available card. A missing or unrecognized result falls back to the legacy renderer. Keep the original image bytes for that fallback instead of re-encoding them.

## Scope And Parity

| Path | Renderer |
| --- | --- |
| Timer Cards: cubes and FTO | Prepared native vector, legacy image fallback |
| Timer Cards: Clock, Square-1, Skewb, Pyraminx, Megaminx | Legacy prepared image |
| MBLD | Existing text/batch path; no diagram key |
| Timer Classic/Split, customization preview, Data Solve Detail | Existing inline WebKit |
| Images, Solve Detail sharing and other export paths | Existing WebKit image rendering |

The other legacy drawing modules, shared puzzle-state functions, and PNG exports remain in use, so no old production resources were removed. Preserving the original interpreter retains its historical handling, including Clock pin tokens in the unmigrated path. It is not evidence that a different interpreter would be compatible.

On the arm64 iOS 26.5 simulator, nine fixed-input native-vs-WebKit pixel checks passed. They cover solved and turned 2x2, FMC bookends, rotations, wide moves, 3x3 through 7x7, custom hex palettes, thicker grid styles, and FTO. The test requires equal backing dimensions and a small bound on pixels whose RGBA channels differ materially. A separate check confirmed the correct 72 ordered fill colors for each of the 27 independent FTO target fixtures at a smaller size and 2x scale. Mounted Timer tests verified actual vector selection (not a silent WebKit fallback), preservation of atomic matching pairs, no mounted WKWebView for the prepared cube picture, and unchanged native refresh-button tracking.

OH, FMC, and 3x3 BLD continue to use the `333` geometry key; 4x4 BLD and Fast 4x4 use `444`, and 5x5 BLD uses `555`. These variants keep their original string, validation, and orientation handling. MBLD intentionally has no prepared diagram. No independent native pixel comparison is claimed for a fallback puzzle or for every possible orientation and palette.

See `build/post-rust-pipeline/native-candidate-verified.log` and the corresponding `.xcresult`; 7 focused tests passed. First two candidate build attempts identified and fixed a misplaced display-scale environment binding and old test assertions that required PNG. The existing refresh test now checks actual output pixels in either snapshot representation.

## Isolated Evidence

Mac14,10, arm64, macOS 27.3 beta build 26C5035r, Release-optimized host probes. Fixed identical inputs, original production HTML, 720 x 540 viewport at DPR 2. The WebKit timing includes returning/decoding the browser-produced PNG; native timings separately measure vector preparation and raster paint, not PNG encoding. These are not iOS UI or launch timings.

| Fixture | New WebKit median, 12 warm (ms) | Native vector median, 24 warm (ms) | Native raster median (ms) | Exact pixel fraction |
| --- | ---: | ---: | ---: | ---: |
| 2x2 | 91.26 | 0.259 | 1.143 | 100% |
| 3x3 | 89.94 | 0.513 | 1.150 | 100% |
| 4x4 | 90.92 | 0.819 | 1.183 | 100% |
| 5x5 | 91.88 | 1.194 | 1.226 | 100% |
| 6x6 | 91.67 | 1.717 | 1.374 | 100% |
| 7x7 | 90.96 | 2.225 | 1.416 | 100% |
| FTO | 92.06 | 1.080 | 1.724 | 97.50% |

Only 26 of 1,123,200 FTO pixels had a channel delta over 24. The separate 72-color check verifies position-by-position state, not just aggregate image similarity. Open `build/post-rust-pipeline/native-probe/comparison.html` for the side-by-side images; each original pair is saved as `<key>.png` and `<key>-wk.png` in the same directory. Quantiles, cold-module initialization, and resource samples are in `native-macos-at-wk-scale.csv`, `webkit-macos.csv`, `pixel-parity-macos.csv` and their resource files. Host peak RSS does not capture WebKit subprocesses, so it does not establish memory savings. No energy, GPU, or physical-device improvement is claimed.

The first WebKit call in the ordered host probe (2x2) measured 966.30 ms; the later first call for each puzzle paid for a new view but not necessarily original system startup. The native probe's initial module/geometry calls were 1.99–3.57 ms. These are distinct harness boundaries, not directly comparable process-cold measurements. Separate simulator recordings show the actual Timer composition and matching color diagrams; the main report gives the timings, resource limits, and artifact locations.

The mounted iOS renderer trace and complete pipeline comparison are in [Post-Rust Pipeline Optimization](post-rust-scramble-pipeline-optimization.md).

## Closeout And Follow-up

On the iOS 26.5 simulator, settled matching text and diagram appeared a median 33 ms after the first stable Timer frame for both 3x3 and FTO, versus 683 ms before (three clips per event per version). This is captured presentation, not process launch or first detectable pixels. Cold SQLite session readiness measured through XCTest changed by less than 1% at the median for both events. The separate RSS samples were higher in the app process and exclude WebKit children; no total-memory conclusion follows.

Final unsigned Debug and Release builds passed the iOS 15.0 minimum-target and resource checks. That does not establish iOS 15 runtime support or physical-device appearance. The original broad suite's failed Timer touch fixture passed on targeted rerun; a fresh comprehensive result is deferred rather than inferred from targeted passes.

At the next release validation pass, check native Cards geometry and palettes on hardware, including light/dark appearance, rapid refresh, and switching between native and WebKit-backed events. Confirm historical diagrams and export paths still look correct in their retained backend. Use matched fixtures and total memory measurements before migrating additional consumers or removing any shared rendering assets.
