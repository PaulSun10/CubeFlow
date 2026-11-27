# Whole-app performance pass

Status: local investigation, implementation, bounded regression, isolated launch
probe, mounted SQLite verification and unsigned generic Debug build completed.
This is not physical-device acceptance: reported FTO waits of 10 seconds or longer
remain unresolved, and no battery/RSS improvement is claimed.

## Executive summary and preservation

Baseline `8484a742` on `main`, including the earlier chart-history, learned-progress, 2x2 checkpoint and WCA parsing optimizations. Those earlier gains are not new gains from this pass. November 17 test maintenance is preserved and separately documented in [its closeout](test-infrastructure-stabilization.md). Initial dirty status is saved in `build/whole-app-fto-nov18/initial-status.txt`.

Four focused improvements:

1. Remove a redundant array clone in the FTO search hot loop, preserving exact traversal and outputs.
2. Replace per-session SQLite count scans with a grouped query, retaining the non-SQLite path and committed snapshot ownership.
3. Reject obsolete Timer generation owners before allocating a diagram WebView, not only after rendering.
4. Reuse one schedule-axis DateFormatter per grid build rather than one per label, with no global cache or stale locale state.

The reported physical FTO 10-second waits are not resolved by these results. See the [dedicated FTO report](fto-tail-latency-nov18.md) for direct distributions, slow seeds, rejected candidates and end-to-end limitations. No user-visible design, native animation, timing rule, protocol, cache freshness rule or OAuth behavior was changed.

## Environment and method

Apple M2 Pro host, macOS 27.3 (26C5035r), installed Xcode 27.2; app-hosted arm64 iPhone 17 Pro simulator iOS 26.5 (23F77), unsigned Debug with `CUBEFLOW_WCA_BROKER_MOCK`, serial execution. Standalone FTO uses macOS JavaScriptCore with a Swift `-O` harness and is a different environment. No physical hardware, production OAuth or backend operation.

Before/after generation uses identical deterministic seeds; production randomness is untouched. SQLite tests create their own temporary database with the actual Core Data model and never use the user's database. Schedule tests alternate baseline/candidate order within the same run and assert exact labels across language/calendar variants. Benchmarks do not overlap compilation or another benchmark. Standard tests and code review are evidence of correctness, not physical performance.

## Measured changes

All values below are milliseconds. Percent reduction is `(before-after)/before*100`. These are the stated operations only, not a claim about total app speed.

| Workload | Before | After | Absolute reduction | Reduction | Samples / limits |
| --- | ---: | ---: | ---: | ---: | --- |
| Direct FTO mean, macOS JSC | 1114.465 | 1048.917 | 65.548 | 5.88% | 216 paired seeds; full runs have different budget counts |
| Direct FTO P95, macOS JSC | 3599.607 | 3327.425 | 272.182 | 7.56% | Same 216 |
| Direct FTO mean, app-hosted simulator | 130.271 | 115.437 | 14.834 | 11.39% | 200 identical seeds/version |
| Direct FTO P95, app-hosted simulator | 417.197 | 379.180 | 38.017 | 9.11% | Same 200 |
| SQLite counts, 256 sessions / 161,000 solves, median | 3106.143 | 33.761 | 3072.382 | 98.91% | Three trials/version; final identity-edge correction included |
| Schedule-axis formatting, 20 builds x 33 labels, median | 29.354 | 1.151 | 28.203 | 96.08% | Seven alternating trials; ~1.41 ms saved per equivalent label batch |

SQLite baseline trials: 2924.70 / 3106.14 / 3148.27 ms; final optimized 52.75 / 33.74 / 33.76 ms in `final-targeted.log`. The earlier optimized revision measured 55.48 / 34.25 / 36.60 ms (98.82% median reduction) and remains in `sqlite-after.log`. This is not 98.91% faster sheet opening. Schedule baseline range 27.921-31.604 ms and optimized 1.078-1.390 ms in `mounted-final.log`. Earlier focused schedule run also passed (27.435 to 1.249 ms median); do not combine the runs or advertise it as navigation latency.

The obsolete-response test measured renderer creation, not a latency percentage: 1 stale response -> 1 unnecessary WebView before; 0 after, while the valid session still generated its diagram. Its deliberately failing pre-fix result remains in `stale-diagram-before.log`.

## Implementations and correctness

### FTO and Timer

All three FTO coordinate-move callbacks return new arrays. Removing the defensive clone leaves random draws, search order, sampling, output notation and exact targets unchanged for the 216 macOS pairs and the iOS golden corpus. Exact scramble equality also holds for all 200 app-hosted pairs. Existing independent geometry vectors and inverse-state tests remain. Scratch-buffer and deeper-pruning experiments were not retained; the latter improved some warm work but increased cold initialization.

Timer already checks request/context ownership when publishing. The same predicate now gates generation delivery and diagram-task entry/finish, before creating a WKWebView. Foreground tokens and prefetch request identities remain distinct. Battle's diagram-free path is unchanged. Current responses, immediate ready-prefetch activation, Cards retention, solve assignment, session/event/device switching and stale callbacks are covered by mounted regressions. Already-started JS or WebKit work is not forcibly canceled; no arbitrary timeout or resampling was added.

### Persistent SQLite

`SessionSolveSnapshotReader` still uses a private queue/context with reset per read. Counts fetch requested session identities and one grouped dictionary result, not individual solves. Empty/missing session IDs remain zero; empty input remains empty. The optimized path is selected only when all attached stores are SQLite. In-memory/non-SQLite fallback retains the original count loop. No schema migration, new index, pending-write ownership or save behavior change.

The fixture has 1k/10k/50k/100k populated sessions plus 252 empty sessions. It verifies descending history order/provenance, exact counts, subset/empty/missing IDs, move and delete corrections. The app's `PersistenceController(inMemory: true)` helper is actually SQLite at `/dev/null`; its name is not proof of fallback coverage. The corrected explicit `NSInMemoryStoreType` fixture passed in `lifecycle-fallback`, verifying the non-SQLite branch, committed-only reads and correction reloads. History reads remain approximately 3 / 23 / 115 / 231 ms median at these sizes; no new history-load speedup is claimed.

The opt-in mounted workload in `PersistentPerformanceTests` passed on the same
real isolated SQLite database and a separate preference suite. Its attributed
run (`sqlite-mounted-attribution.log`) observed:

| Mounted workload | Final observation |
| --- | ---: |
| Initial 10,000-solve publication | 411.069 ms |
| Four session-choice actions | 2.173 / 0.597 / 0.479 / 0.513 ms |
| Dismissal to final 100,000-solve publication | 1422.637 ms |
| Select All, 100,000 solves | 130.387 ms |
| Deselect All | 88.336 ms |
| New Solve construction | 30.884 ms |
| Save/notification to 100,001-solve publication | 586.063 ms |

The test asserts no intermediate database reload while the session sheet is open,
one final reload, exact selected/visible counts, and visibility of the newly saved
solve. Intervals include polling and the oracle's visible-ID Set construction;
they are single-run observations, not before/after UI speedups or frame pacing.
Main-context registered Solve objects remained zero through initial/final history
publication and selection, then rose to 100,001 during Solve construction. That
localizes registration to insertion, not snapshot/count reading. Registration can
include faults: no claim that all objects' fields were realized, and no RSS or
allocation-byte measurement. Inverse-relationship handling is a plausible source,
not yet isolated; changing the persistence write path is deferred pending targeted
fault/transaction profiling. Existing average-list entries already share
ArraySlice windows rather than duplicating all solve windows; preserved unchanged.

Final review caught an edge not covered by the many-session fixture: the model
has no uniqueness constraint on Session UUID. The grouped path must sum distinct
relationship groups mapping to the same UUID, matching the old predicate, not
overwrite them. The correction is included in the final optimized trials. A
separate real SQLite test with two distinct Session objects sharing one UUID
requires all three solves to match a direct legacy-style count; it passed.

### Schedule

One formatter is configured with the exact existing `appLocale`, CubingChina timezone and `HH:mm` format for each label batch. No cross-language/global cache is retained. Minute-based ForEach identity, positions, day selection, now line, scrolling and entry buttons are unchanged. Output comparisons cover the current 19 language identifiers (the app has 79 tracked localization resources); this is not a translation change.

## Whole-app review and unchanged areas

| Area | Current evidence / decision |
| --- | --- |
| Cold launch / first frame | CubeFlowApp initializes persistence/language, queues native/resource preparation, and optionally reserves only the persisted eligible visible event. Root retains deferred tabs and starts Broker restore independently. No new startup scheduling change: no paired trace safely attributes the remaining black interval. The isolated fixture launch metric was 1.535 s mean, 0.795% RSD across five launches (1.517-1.549 s); not a reboot-cold launch or real native scramble measurement. Warm foreground controls: three samples, median 1717.002 ms, range 1680.653-1734.067 ms, including XCTest activation/polling. There is no compatible paired startup baseline, so no startup speedup is claimed. |
| Mounted tabs / first use | Current 1,000-solve mounted root observation: Timer 99/333 ms, Data 632/271 ms, Algs 640/353 ms, Explore 792/258 ms, Settings 700/384 ms first/reentry, including native layout and screenshot drawing. Data initial publication 936 ms with one fetch. These are single-run observations, not comparable before/after or a launch speedup. Deferred identity is retained; no speculative tab prewarming. |
| Native scrambles / events | FTO has separate workers and real measured generation; 4x4 Fast is local random moves. Native TNoodle Simulator generation is unavailable, so real non-FTO tail latency cannot be measured here. Registry mapping, launch ownership and actual Timer lifecycle tests protect event/session consistency. The simulator touch fixture is test maintenance, not a production generation optimization. |
| Active timing callbacks | Timer and Battle display timers use a configured 1 ms interval at thousandths precision (10 ms at hundredths), and invalidate when inactive. This is a potential active-use CPU cost, not a measured callback count or power result. A display-cadence change needs separate inspection/penalty/hardware timing verification; it was not mixed into the final verified optimization set. |
| Data / statistics / persistence | Grouped counts are the new measured bottleneck removal. Snapshot loads, index/statistics workers, generation checks and record cancellation remain. Prior chart/average-window optimizations are preserved. Large UI scrolling, persistent-store first publication, backup preparation, search/Move/Delete and memory peaks are not all newly benchmarked; existing regressions are not latency measurements. No migration or broad query rewrite. |
| Settings / shared rendering | Root Settings installs a broad Solve FetchRequest used by the nested Timer-preview streak. This is a potential first-entry/observation cost, not a proven latency source. Relocating ownership needs mounted large-store/live-preview tests; left unchanged. No Settings redesign, search or editor implementation. |
| Algs / training | Finite enum-keyed raw/normalized library caches, existing normalized search/grouping, palette invalidation and prior one-entry progress cache remain. Recognition Trainer updates parent `now` every second and derives weak-review records in its body; isolating the ticker is a possible future measured optimization, not an implemented gain. No content reduction, new caching or training semantics change. |
| Explore / Competition / WCA | Schedule formatting is the only new production change here. Actor-owned public snapshot caches retain memory/disk/age bounds and source identity; Live is excluded from persistent official metadata. WCA public cache coalescing/freshness and existing parser optimization preserved. No network speedup, auth, retry or native Filter change. |
| Smart Cube / Guidance | Reviewed one native owner/latest-state slot, exact short worker, cancellation tickets, source/target/device validation and deduplication. On-demand renderer pauses while settled and stops when hidden/backgrounded; ownership and subscriptions stop on dismantle. Existing simulated-stream/mounted regressions are part of verification, not physical BLE/GPU measurements. No protocol/solver/state algorithm rewrite. |
| Battle | Shared current/one-ahead round assignments, both-ready gating, per-player devices/inputs and completed-round barrier remain. Deep stabilization tests pass for no-op updates, partial round restoration and disconnect ordering. No new Battle optimization or UI/timing change. |
| Share/export | Existing serialized encoding and bounded multipart report strategy preserved. Focused test observed 128-row bitmap 48,234,240 bytes (1258 x 9540), 35.685 ms synchronous drawing; separate async preparation 27.404 ms main / 91.714 ms total. This is output bitmap size, not process peak RSS, and not a new improvement. Accepted report/highlight appearance is frozen. |

## CPU, memory, resources and lifecycle

- Mounted stationary virtual cube: 0 application display-link callbacks in 500 ms, continuous rendering false. Wake/settle/background-resume test passed. This verifies existing behavior, not a new energy reduction.
- FTO reserve bounds stored plus in-flight work to four with two independent engines; each retains its own tables. The interpreter is separate. Sharing JS objects across queues or discarding difficult states was rejected.
- Public detail snapshot cache limits are 16 MiB memory / 96 MiB disk, 16 MiB entry / 64 entries; WCA profile store also has explicit count/disk limits. Enum-keyed Alg caches are finite, though retaining both raw and normalized payloads may deserve a measured memory study.
- Grouped counts avoid repeated solve-table scans and do not fetch individual Solve objects. The mounted test observed zero main-context Solve registrations through loading/selection, but insertion registered the entire selected relationship. No paired RSS/allocation-byte measurement was made, so lower process memory is not claimed.
- Existing ScrambleDiagramImageRenderer retains active renderers until navigation completion; the early ownership guard prevents obsolete starts but does not cancel an already active render. Hangs, peak WebKit memory and physical energy remain unverified.
- Data record-detail tasks and some detached chart work are potential lifecycle follow-ups; no broad asynchronous rewrite was attempted without a reproducer.
- No physical battery, thermal, GPU or BLE improvement is claimed. No cache deletion, simulator cleanup, global preference reset or background-task workaround was performed.

## Verification and evidence

All raw logs/result bundles are in `build/whole-app-fto-nov18/`:

| Run | Result |
| --- | --- |
| `fto-ios` | 3 XCTest passed: baseline/optimized 200 seeds each, pathological exact corpus/inverse |
| `fto-pool` | 41 Swift Testing passed in 3 suites; 32.105 s test-operation span |
| `sqlite-before` | Persistent fixture passed, 16.690 s test case |
| `sqlite-after` | 2 XCTest passed, including reader cross-store/reload regression |
| `mounted-schedule` | 6 XCTest passed; new workloads, clock tests and mounted five-tab probe |
| `stale-diagram-before` | 1 intentional baseline failure: obsolete renderer allocation, not hidden |
| `mounted-final` | 29 XCTest + 7 Swift Testing passed; 61.915 s test-operation span |
| `app-regression` | Completed: 938 XCTest passed, 1 test failed (two failure diagnostics), 8 skipped; 363 Swift Testing passed. 846.606 s operation span. Not a full pass. |
| `final-targeted` | 9 XCTest + 1 isolated launch UI passed, including unchanged Screen Awake assertions and duplicate-UUID counts; 87.863 s operation span |
| `app-regression-final` | Completed: 939 XCTest passed, 1 failed, 8 skipped; 363 Swift Testing passed. 845.501 s operation span. Same Screen Awake driver failed at a different navigation hop. |
| `lifecycle-fallback` | 5 XCTest passed: native selection policy, explicit non-SQLite fallback, and independent programmatic navigation coverage; 29.230 s operation span |
| `app-regression-native-policy` | Complete full app run: 940 XCTest + 363 Swift Testing passed, 8 skipped, zero failures; 848.354 s operation span. Result bundle: 1303 passed / 1311 total. |
| Isolated launch UI | Passed; five metric launches + three foreground activations, 39.704 s test case; no unrestricted UI matrix |
| Generic iOS Debug / localization | Unsigned generic Debug passed, normal app configuration without Broker mocks, MinimumOSVersion 15.0; 79/79 localization files passed syntax validation |
| Optional mounted SQLite | `sqlite-mounted-lifetime` and `sqlite-mounted-attribution` passed; final case 10.403 s, operation 30.626 s. Same production revision; test-only fixture added after the full run. |

Native hosting/QoS and WebKit RunningBoard entitlement/process diagnostics appeared. The focused result bundle associates its priority-inversion warning with `DeepStabilizationTests.testQueuedBriefDisconnectIsNotLostByReadingNewerConnectedState`, not the FTO/schedule/count code; this is localization to a test, not proof the underlying warning is harmless. Existing test-source deprecations (`coordinateSpace`, `UIScreen.main`) and an immutable-variable suggestion also remain. Xcode additionally reported inability to locate `simctl` during diagnostic collection in a passing focused run despite the invocation's explicit DEVELOPER_DIR; preserve this warning separately from test outcomes. No assertion was weakened, no test failure was silently dropped, and no broad UI suite/repetition template was run.

The two initial broad runs failed
`ScreenAwakeTests.testMountedRootTracksTabsSceneAndPreferenceNotTimerOrBattleModes`,
first waiting to return to Timer and then entering Explore. It passed in the
saved November 17 broad run and in the fresh final-targeted run with unchanged
assertions. Diagnostic logging identified a rapid write/reset loop on the one-shot
`requestedIPhoneTab` command, alongside SwiftUI multi-update-per-frame warnings.
The policy test now uses public UIKit tab-selection/delegate delivery and asserts
both the selected native index and expected idle-timer state. It retains the same
two-second wait, all input/Battle/scene/preference cases, and disabled-state checks.
No production policy/navigation fix was made or claimed. The independent
`WholeAppPerformanceTests` still exercises programmatic requests through all tabs.
Both the revised policy and that existing programmatic test passed together.
The final full run passed independently, not by combining isolated retests. This
does not prove arbitrary same-frame command sequences are supported. Eight skips
are five unsigned Keychain entitlement cases, one real-provider opt-in probe, and
the two opt-in direct FTO latency methods (already measured separately). Existing
three Glass title-drift UI failures remain documented in the maintenance report;
that separate UI suite was not rerun or silently declared passing here.

The optional mounted fixture initially failed compilation on a timing-variable
typo (`sqlite-mounted`), then hit a real fixture-teardown exception after all
workflow observations (`sqlite-mounted-corrected`): SwiftUI still held Session
faults when the test removed its temporary store. Fixed only the test ownership:
detach the hosting controller, release probe closures, wait for controller/view
deallocation, reset the test context, then close/delete its own store. A failed
detach retains the fixture instead of prematurely invalidating it. Both corrected
runs passed. The original failed artifacts remain; no app rendering workaround or
artificial delay was introduced. Subsequent changes after the full passing run
were confined to this opt-in fixture/diagnostics and documentation, not production.

## Remaining risks, acceptance and release-note limits

1. Highest priority: physical FTO >10-second tails remain unresolved. Capture cold/warm process, queue, generation and diagram timings together on an authorized device, with long practice and rapid request/navigation cases.
2. Startup/first-use: measure real persisted FTO and representative native events, first visible frame vs usable target/diagram; do not infer this from a warmed mounted test or fixture launch metric.
3. Data: many-session sheet count responsiveness and count freshness on hardware; 100k history scrolling/search/Move/Delete, backup completeness and cancellation. The new mounted session/selection/save checks pass in the simulator, but insertion-side registration of 100k objects needs fault/transaction and RSS profiling before changing write ownership. A registration count is not a realized-object or byte count.
4. Smart Cube/Battle: two real cubes, rapid turns and camera interactions, guidance freshness, idle energy and background restoration. Simulated correctness does not prove radio/GPU behavior.
5. Schedule: language/numerals, day and room selection, now line and scrolling unchanged visually; no whole-screen 96% claim.

Defensible release-note candidates: "Reduced many-session solve-count query time by about 99% in a 161,000-solve SQLite simulator benchmark." "Reduced FTO search allocation overhead; a 200-state simulator comparison measured about 9% lower P95 generation time." "Avoided preparing diagrams for obsolete Timer requests." "Reduced repeated schedule-axis formatting work." Do not say FTO stalls fixed, app launch accelerated, memory reduced by a percentage, or battery life improved.

## Reproduction and verification boundaries

Use the bounded runner and explicit iOS 26.5 simulator UUID documented in the
maintenance closeout. `-only-testing:CubeFlowTests` is the full app unit/integration
scope; it includes mounted production views and Swift Testing, not the full UI
test target. Keep `CUBEFLOW_WCA_BROKER_MOCK` confined to those test builds.

Select `PersistentPerformanceTests` for the actual temporary SQLite workload.
Prefix the runner with
`TEST_RUNNER_CUBEFLOW_SQLITE_MOUNTED_BENCHMARK=1` to include its additional mounted
100k workflow (ordinary runs omit only that optional branch). Preferences use a
new suite; no personal database/domain is reset. UI lifecycle must fully detach
before removing the test store. Keep failed logs and do not count a restarted
zero-test phase as a passing workload.

For FTO use the dedicated report's seeded CLI and opt-in app-hosted commands;
node profiling is a separate instrumented mode, not the latency baseline. For
launch select `WholeAppLaunchPerformanceTests` only; it uses the existing isolated
touch fixture and cannot measure native TNoodle or persisted FTO restoration.
Subsequent optional-fixture edits were compiled and tested separately; production
source did not change after the passing generic build or the full passing run.

## Changed-file inventory and final state

Production: `CubeFlow/Resources/DrawScramble/fto_engine.js`, `CubeFlow/Models/SessionSolveSnapshotReader.swift`, `CubeFlow/Views/iPhone/TimerTabView.swift`, `CubeFlow/Views/iPhone/CompetitionTimedScheduleView.swift`. DEBUG observation only: `CubeFlow/Views/iPhone/SmartCubeTimerGuidanceProbe.swift` plus its guarded call site.

New tests: `CubeFlowTests/FTOSearchEquivalenceTests.swift`, `CubeFlowTests/Fixtures/fto-search-baseline.json`, `CubeFlowTests/PersistentPerformanceTests.swift`, `CubeFlowTests/WholeAppContinuationPerformanceTests.swift`, `CubeFlowUITests/WholeAppLaunchPerformanceTests.swift`. Existing `CubeFlowTests/ScreenAwakeTests.swift` corrects only the policy test's navigation driver and adds diagnostics; assertions/timeouts and production code remain. Harnesses: `Scripts/benchmark-fto-jsc.swift`, `Scripts/summarize-fto-benchmark.py`. Documentation: this report, the FTO report, and established results only in ROADMAP.

Pre-existing November 17 maintenance, three Xcode metadata files, eleven untracked screenshots and earlier accepted implementation remain unchanged by the performance work. No staging, commits, push, version change, signing/archive/upload, dependency installation, backend or physical operation. Whitespace checks passed. Branch `main`, HEAD `8484a742`, tracked-upstream ahead/behind 0/0 (no remote fetch); empty index. Final worktree: 22 modified tracked files, one pre-existing tracked deletion, 24 untracked entries. This includes prior maintenance/assets, not 47 new performance changes. Task-generated Python bytecode was retained under the ignored evidence directory; no additional Mac/simulator cleanup. No compiler/test/benchmark processes remained at closeout.
