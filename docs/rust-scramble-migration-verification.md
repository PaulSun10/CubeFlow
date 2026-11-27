# Rust Scramble Migration Verification

CubeFlow now uses the published, unmodified tnoodle-rs 0.1.1 for scramble
generation. No TNoodle Native, Graal isolate or JavaScript FTO generator is
linked or bundled. Build setup, ownership and distribution instructions:
[Rust scramble engine](rust-scramble-engine.md). No app version or production
service settings were changed. The original dirty state is recoverable from the
verified archive, status and patch in the local ignored
`build/rust-engine-migration/` directory.

## Event Coverage

| CubeFlow event or variant | Generation path and constraints |
| --- | --- |
| 2x2 | Upstream random state, 11-turn generation and minimum distance 4 |
| 3x3; 3x3 OH | Shared standard 3x3 random-state route and upstream 200 ms search setting |
| 3x3 FMC | Dedicated upstream random-state route, axis restrictions and one `R' U' F` prefix/suffix, 200 ms search setting |
| 3x3 BLD; MBLD | Upstream no-inspection orientation handling, 200 ms per member, original Swift batching and ownership |
| 4x4; 4x4 BLD | Upstream 4x4 random-state search; BLD selects no-inspection variant |
| Fast 4x4 | Existing Swift 40-turn random-turn path, no repeated axes, unchanged |
| 5x5; 5x5 BLD | Upstream random turns; BLD uses its explicit orientation variant |
| 6x6; 7x7 | Upstream size-specific random-turn paths |
| Megaminx, Pyraminx, Skewb, Square-1 | Corresponding upstream puzzle and notation; Square-1 also passes CubeFlow's independent state replay |
| Clock | Upstream dial notation with no terminal pins; stored pins still round-trip and change the diagram |
| FTO | Upstream FTO3Phase random-state generation; independent historical sticker replay and unchanged 4-entry reserve |

The Rust ABI tests generate and replay all 17 upstream registry entries,
including its 4x4 random-turn variant for auditing. The latter is not used by
the production Fast 4x4 UI. Three scratch-owning puzzles (FTO, 4x4 and 4x4 BLD)
keep one instance per worker lifetime; original global tables are shared.
The same host tests cover ABI null/error ownership, panic containment, two
concurrent FTO requests and fresh solver validation for 27 recorded targets.
The app's independent replay also compares the target and the already
recorded Rust solution for each of those 27 cases. Separate development-time
replay matched the old sticker interpreter on 550 sequences. These checks
verify legality and matched target reproduction, not uniformity, all possible
states or WCA approval. The previous Java 0.18.1 build and the Rust port are
not treated as byte-identical preferences or identical PRNG streams.

The C++ Min2Phase source and Objective-C++ Guidance bridge have no diff.
Scramble and diagram ownership, two producer queues, prefetch capacity and
completion rejection remain Swift responsibilities. The Timer customization
preview now requests real non-FTO scrambles off the main actor, with an
immediate local sample and stale-result rejection. The existing synchronous
Nearby Battle host-round generation path is unchanged aside from the engine it
calls; this pass does not claim that path is free of main-thread wait.

## Native Build and File Inventory

- Added: `RustScrambler/{Cargo.toml,Cargo.lock,src/lib.rs}`,
  `Scripts/build-rust-scrambler.sh`, `CubeFlow/RustScrambleBridge.h`,
  `CubeFlow/Views/Shared/RustScrambler.swift`,
  `CubeFlow/Resources/DrawScramble/fto_state.js`,
  `CubeFlowTests/RustScrambleIntegrationTests.swift`, the 27-row FTO replay
  fixture, pinned source archive and Rust notice texts.
- Rewired: app project and bridging header, Timer pipeline and preview, FTO
  pool producer and diagram input, About attribution, Swift regression
  tests, and build/provenance/planning docs.
- Removed: both slices and all headers in
  `Vendor/TNoodleLibNative.xcframework`; `TNoodleNativeBridge.{h,m}`;
  `TNoodleScrambler.swift`; the legacy Xcode embed/sign and header entries;
  `Config/TNoodleRuntime`; `Scripts/package-tnoodle-framework.sh`,
  `Scripts/test_tnoodle_packaging.py`, and the old binary-specific
  `Scripts/verify_tnoodle_source_delivery.py`; bundled Java/Graal-only
  notices; `TNoodleFrameworkTests.swift`; production `fto_engine.js`.
- Retained: original historical TNoodle source archives and their reports,
  all independent diagram modules, historical JS benchmark script and its
  input checkpoint, and all C++ Guidance sources.

On Apple M2 Pro / macOS 27.3 (26C5035r), Xcode/SDK 27.2 with Rust 1.100.0:
the locked ABI Release tests passed (4/4), both unsigned generic iOS builds
passed, and Mach-O device/simulator load commands report minimum iOS 15.0.
The universal simulator archive contains both x86_64 and arm64. A repeat
took 0.06 and 0.02 seconds of Cargo work for the two cached slices and retained
the archive timestamp. A separately vendored, offline Release build also
passed for ARM64 iOS. Locale validation passed 19 tracked catalogs, and the
project, app manifest and shell script parse. Signing, an iOS 15 runtime, and
non-iOS runnable builds are not inferred from these checks. Resolved macOS,
visionOS and visionOS Simulator build settings retain their prior platform
list and do not select Rust linker flags.

## Bundle Size

Logical bytes for pre-existing pre-migration device builds versus new
unsigned device builds. The historical builds are not a controlled
engine-only binary pair; use the direct legacy-artifact disappearance as
the engine-specific evidence. MiB use 1,048,576 bytes.

| Device build artifact | Before | After | Change |
| --- | ---: | ---: | ---: |
| Debug app bundle | 285,861,372 | 251,206,799 | -34,654,573 B (-33.05 MiB, -12.12%) |
| Debug app code dylib | 117,554,408 | 120,699,304 | +3,144,896 B |
| Release app bundle | 232,507,955 | 203,514,487 | -28,993,468 B (-27.65 MiB, -12.47%) |
| Release executable | 64,354,216 | 73,095,920 | +8,741,704 B |
| Embedded TNoodleRuntime dylib (each) | 37,775,744 | 0 | -36.03 MiB |
| FTO app resource (Debug) | 40,869 | 4,085 | -36,784 B |

Historical feasibility: the complete XCFramework was 76,106,125 bytes
(72.58 MiB, both architectures). The previous all-17-event stripped ARM64
probe was 1,232,384 bytes on iOS. Neither is a signed, thinned download
size or a measurement of Rust's contribution to the linked app executable.
The current generated ARM64 device static archive is 22,091,664 bytes; it is
a link input, not a file inside the bundle.

## Performance Evidence

The existing [feasibility records](../build/tnoodle-rs-feasibility/RESULTS.md)
remain separate from the integrated app. On the M2 Pro macOS matched-state
probe, FTO cold table initialization was 2,083.59 vs 255.66 ms (three fresh
processes per engine). For 24 paired targets, JS vs Rust P50/P95/max were
654.81/1,626.26/3,313.49 ms vs 15.62/142.76/213.83 ms. The same probe saw
whole-process peak RSS increase from 76.42 to 101.66 MiB (+25.24 MiB);
these numbers do not measure incremental app memory. Three extra difficult
states and the 27-case independent replay are retained in that evidence.
The previous Intel iOS 18.6 Simulator comparison matched the two native
engine workloads, including the 200 ms policy for 3x3 variants. It did not
compare physical iPhones. Do not turn the 41.9x FTO solver median into an
app-level claim.

The actual mounted Cards test used the original app harness, ARM64 iPhone
17 Pro Simulator, iOS 26.5 (23F77), unsigned Debug with Broker mocks. The
comparison below uses the latest warm-host JS run (not the cold-start
baseline). Both engine draws and host scheduling differed. It measures the
paired result, not just the solver, and cannot establish a causal or general
percentage improvement.

| Mounted operation | JS baseline | Rust run |
| --- | ---: | ---: |
| First paired text/diagram in the warm host | 758.98 ms | 540.09 ms |
| Ready Next median, eight forced ready-prefetch samples | 0.785 ms | 0.767 ms |
| Rapid pending Next median, 16 samples | 419.57 ms | 396.14 ms |
| All Next median / nearest-rank P95 / max, 24 samples | 406.31 / 450.22 / 742.59 ms | 391.89 / 502.67 / 543.78 ms |
| Completed generation-delivery median / P95 / max, 30 samples | 27.11 / 45.23 / 54.30 ms | 27.59 / 48.23 / 55.59 ms |

Both runs completed all 24 Next operations, with eight deliberately forced
ready-prefetch observations. The delivery series omits one outstanding
background prefetch at teardown. The warm app path still spends substantial
time between a request and paired rendering; some percentiles did not
improve in these observations. The mounted test also verifies rapid
cross-event/session changes and the final solve's exact assignment.
Evidence: `build/whole-app-fto-nov18/mounted-final.log` and
`build/rust-engine-migration/final-simulator-retry.log`, `[FTOMounted]`
records. The earlier cold-host mounted value (2,531.68 ms) is not
comparable to the warm Rust value.

The existing end-to-end FTO startup test launched the app five times with
the same persisted-session fixture. From the XCTest launch request to return,
the historical JS median was 3,022 ms and the Rust median was 3,006 ms.
From request to visible valid Cards scramble, the medians were 4,180 ms and
4,198 ms. The five Rust values were 5,085, 4,268, 4,198, 4,101, and 4,081 ms.
All five were usable. This includes XCTest launch, quiescence and AX polling,
not process-only startup or the first compositor frame; the medians do not
show a meaningful startup difference.

For those five Rust launches, the host sampled only the simulator app
process at about 4 Hz: 64 samples, highest observed RSS 390.09 MiB. This
does not include WebKit child processes or reliably capture short spikes.
No matching JS app RSS series was saved, so no app-memory delta is claimed.
In the full test app's first concurrent reserve refill the two initial
production calls took 427.1/452.4 ms (table work plus generation and wait);
the next two took 31.7/62.7 ms. No raw app-only FTO initialization latency
was isolated. Separate physical tests are still required for RSS, memory
pressure and difficult-state tails.

Evidence: [historical startup](targeted-performance-followup-nov18.md#startup-real-persisted-event-path-isolated-store);
`[TargetedStartup]` and `[ScramblePerf]` in the final simulator log,
and `build/rust-engine-migration/fto-launch-rss.tsv`.

## Final Regression

- Pre-removal simulator integration: ten XCTest and 17 Swift Testing cases
  passed, including every Timer event, Clock pin changes, resource loading
  and independent FTO geometry. The old runtime files were still present,
  but not used by the selected generation path.
- Clean final simulator output: **1,311 passed, 6 skipped, 0 failed** from
  `xcresulttool`. This is 944 app XCTest passes, 363 Swift Testing passes
  and four UI passes. The skips are the opt-in real-provider probe and
  five real Keychain checks; no live account was used.
- UI: five-launch Cards readiness, Cards/Classic digits and blank touch,
  dynamic upper hit region and native controls, and inspection exit
  without solve creation all passed on the iOS 26.5 simulator. The
  app-unit target includes the Smart Cube and Battle regressions.
- Rust ABI Release tests: 4 passed, 0 failed. Unsigned generic iOS Debug
  and Release: both passed. Vendored offline ARM64 build: passed.
- The first clean simulator invocation found a missing Core Data test
  import. The retry after adding that import ran the complete suite.
  The log retains existing test-source warnings and simulator WebKit/RBS
  noise; these did not produce a final failure. No assertions were relaxed
  to achieve the final result.
- `git diff --check`, locale validation, and Xcode project, privacy
  manifest and shell parsing passed. The app source/runtime inventory
  found no TNoodle Native, Graal isolate code, JS FTO generator or their
  packaged binaries in the clean device apps.

Local evidence: `build/rust-engine-migration/final-simulator-retry.xcresult`,
`final-simulator-summary.json`, `rust-tests-final.log`,
`iphoneos-debug.log`, `iphoneos-release.log`, and the link audits in
the same directory.

## Privacy and Release Boundaries

The Rust crate uses `getrandom`'s iOS CommonCrypto entropy backend and local
SHA-1 hashing for its PRNG. It does not use Java/SunJCE, implement user-data
encryption, or call network APIs for generation. Linked symbol inspection
shows the elapsed-search clock and Rust standard-library imports. Debug
includes general filesystem metadata helpers; Release retains `fstat`. A
Release disassembly finds two `fstat` callers, both in Rust std (Gimli
backtrace symbolization and a general file-read helper). A linked helper is
not evidence of an active puzzle-generation timestamp read. No new privacy
reason was asserted or manifest edited. Reassess linked
runtime calls and App Store processing in the final distributed artifact
against [Apple's requirements](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api).
Removing old Java/Graal does not cure prior builds' source gaps or clear
unrelated licensing and store-distribution gates. The matching source bundle
workflow was tested locally, not published.

## Physical Acceptance Still Required

1. Start fresh on a real iPhone in Cards and Classic with no previous target.
   Inspect first usable scramble/diagram and rapid Next, including cold
   FTO, 3x3, 4x4 and several MBLD members. Record slow samples rather than
   timing only the fastest run.
2. Switch events/sessions while generation is pending. Start and save a
   solve; verify its exact scramble and diagram through Data and backup
   round-trip. Include a historical Clock solve with pin tokens and a new
   Clock solve with none.
3. Use Touch, hardware timing, and a connected Smart Cube. Verify target
   construction, Guidance freshness, and inspection/cancellation. Check
   shared scrambles and round transitions in Battle.
4. On a representative lower-memory device, measure first and steady-state
   FTO memory, high-tail latency, memory warning/foreground recovery and
   energy. Simulator RSS cannot substitute for this.
5. Run on an older iOS runtime, then inspect the actual signed distribution
   archive, link contents, privacy report and exact corresponding-source
   package before any distribution decision.

## Repository State

The branch remains `main` at `8484a7422`, with no staged changes or
new commits. The checkpoint's SHA-256 passed; 46 unrelated dirty files
match it byte-for-byte and the pre-existing deletion is still present.
The migration remains uncommitted with the existing local work. No pushes,
deployments, signing/upload operations or physical-device tests were done.
