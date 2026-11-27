# Targeted performance and reliability follow-up

This pass starts from the dirty worktree after the [November 18 whole-app pass](whole-app-performance-nov18.md), at HEAD `8484a742`. It covers only the seven follow-ups below. The [earlier FTO improvements](fto-tail-latency-nov18.md), previous performance results and [maintenance findings](test-infrastructure-stabilization.md) are not new gains and remain intact. Initial status and tracked diff, commands, raw samples and result bundles are under the ignored `build/targeted-nov18/` directory. No production account, physical device or personal solve store was used.

| Priority | Item | Disposition |
| --- | --- | --- |
| P0 | FTO solver tails | Investigated; no safe worthwhile change retained. Both new candidates failed the cold/warm trade-off. |
| P1 | Timer and local Battle display cadence | Implemented and locally verified. Display invalidation is decoupled from recorded time. |
| P1 | SQLite insertion | Investigated; no safe worthwhile change retained. Supported inverse assignment is the registration trigger. |
| P1 | Startup readiness | Investigated; no safe worthwhile change retained. Real FTO readiness was observed, but no attributable scheduling improvement was established. Native TNoodle is not executable on this destination. |
| P2 | Settings observation | Implemented and locally verified. Move solve observation to the streak consumer. |
| P2 | Recognition Trainer | Implemented and locally verified. Clock changes no longer rebuild the parent. |
| P2 | Glass title origin | Investigated; no safe worthwhile change retained. Two failures reproduced; no assertion change. |

## FTO: two solver candidates screened, neither retained

Phase two searches five order-three axes (two non-identity powers each), with last-axis/canonical commutation restrictions and source candidates from phase one. The four-coordinate state is edge group/order, RL centers, corner configuration and symmetry-normalized UF centers. The bound takes the maximum of a joint edge/RL pruning distance and a corner/UF mismatch bound. UF color symmetry is already folded into its normalized coordinate and tracked by the low nibble; folding more axes without proving move/goal equivalence was not attempted. Tables remain per queue-confined engine. Sharing live JavaScript objects across contexts would violate that ownership; persistent tables would need format/version/validation and measured physical cold cost.

Two new bounded experiments, using copies of the current production JS, 6 matched seeds each. macOS 27.3 / Apple M2 Pro, standalone JavaScriptCore, optimized Swift harness with node instrumentation, no overlapping build. Times include the same generation/interpretation path as the existing node harness. These are deliberately adverse screening seeds, not representative population percentiles.

| Seed | Baseline generation / phase-two visits | Failed-subproblem table | Stronger typed pruning table |
| --- | ---: | ---: | ---: |
| 2468135, cold | 2132.75 ms / 56,337 | 2210.53 ms / 55,017 | 6077.56 ms / 56,337 |
| 10532268, warm control | 47.05 ms / 13,141 | 52.52 ms / 13,122 | 47.19 ms / 13,141 |
| 5924192 | 6595.97 ms / 11,318,418 | 9192.77 ms / 10,799,999 | 5820.13 ms / 10,332,997 |
| 3620154 | 5151.88 ms / 8,871,036 | 6988.50 ms / 8,362,505 | 4435.82 ms / 8,005,866 |
| 4876902 | 4208.74 ms / 7,246,628 | 5706.01 ms / 7,116,101 | 3117.43 ms / 5,636,360 |
| 11386664 | 5555.22 ms / 9,946,700 | 7567.63 ms / 9,346,907 | 5114.96 ms / 8,338,661 |

- **Exact failed-subproblem lookup:** bounded direct-mapped table for phase two only, keyed by full coordinates, remaining depth and previous move. Only failure results are cached, including the distinct sibling cutoff result. The first experiment explicitly failed its single-number key-width guard and recorded the failed start; the corrected paired-key experiment completed all six. Its modest visit reduction did not offset lookup cost; the slowest seed became 39.37% slower. No implementation retained.
- **Stronger typed joint pruning:** precompute both powers of the separable edge and RL transitions and build packed distances with forward/reverse layer scans, raising the unknown distance floor from 11 to 13. Both directions are present, so reverse scanning computes the same shortest-layer relation. This evaluated a different construction method as well as a stronger bound. Warm difficult states improved, with 8.7% to 22.2% fewer phase-two visits; first generation became roughly 2.85x slower. Phase two itself took about 35 ms on the cold sample in both paths; the trade-off is initialization. No implementation retained.
- All six completed targets, scramble strings and RNG draw counts match exactly across all three engines. No started request was censored in the completed comparisons; the failed key-width experiment is separate. The corpus and bounded search scripts remain unchanged. There is no new production solver candidate requiring a full 200/216-state comparison. The published P50/P95/P99 and threshold distributions in the prior FTO report still describe the retained engine, not these rejected candidates.
- A stronger heuristic remains promising only if its startup cost can be reduced or safely amortized. Without that evidence, stop at two candidates. No change to sampling, legal state space, reserve, queue scheduling or solve assignment. Physical 10-second waits are not resolved.

## SQLite insertion: inverse relationship attribution

The separated stages use the actual model on temporary SQLite, with an isolated writer and 1k, 10k, 50k and 100k existing solves in the target session. Counts are `registered Solve objects / non-fault Solve objects`. The one new solve is populated before relationship assignment.

| Existing solves | Before | Construct without session | Set session | Assignment wall time | Save wall time |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1,000 | 0 / 0 | 1 / 1 | 1,001 / 1 | 0.49 ms | 0.66 ms |
| 10,000 | 0 / 0 | 1 / 1 | 10,001 / 1 | 3.11 ms | 1.60 ms |
| 50,000 | 0 / 0 | 1 / 1 | 50,001 / 1 | 14.25 ms | 6.18 ms |
| 100,000 | 0 / 0 | 1 / 1 | 100,001 / 1 | 28.33 ms | 13.96 ms |

The inverse session-to-solves relationship was still a fault after construction and ceased to be a fault immediately at the supported `solve.session = owner` setter. Existing solves were registered as faults, not realized records. Processing pending changes and save did not increase this registration count. The fixture checks persisted count, penalty, provenance and scramble. Earlier mounted publication evidence is separate and remains valid, not a paired measurement here. No RSS or reliable retained-byte comparison was made. Bypassing inverse maintenance or changing context/pending-write ownership would introduce a greater correctness risk than justified by the evidence. No persistence change retained.

## Retained presentation and ownership changes

Mounted app-hosted fixtures, same iPhone 17 Pro Simulator (iOS 26.5, 23F77), Xcode 27.2, unsigned Debug with WCA mocks. Measurements are single controlled observations per configuration from `baseline.log` and `focused-corrected.log`, not population distributions.

| Operation | Before | After | Difference |
| --- | ---: | ---: | ---: |
| Timer display callbacks, thousandths (~1.50 s) | 1,003 | 89 | 914 fewer (91.13%) |
| Timer display callbacks, hundredths (~1.50 s) | 151 | 90 | 61 fewer (40.40%) |
| Root Settings registered solves, 1,001 rows | 1,001 | 0 | 1,001 fewer |
| Root Settings registered solves, 11,002 rows | 11,002 | 0 | 11,002 fewer |
| Trainer parent reevaluations, 3.2 s | 3 | 0 | 3 fewer; 3 label updates in both runs |

- **Timer and local Battle:** Use a display-linked presentation callback while visible and running, with no forced refresh-rate cap. The clock continues to be the existing date anchor; touch-stop evaluates elapsed time at stop, rather than reading the last painted tick. Off and Inspection Only skip the pure solo presentation callback; the existing GAN display path remains live. Resign-active, deactivation and stop invalidate presentation; restart does not replace timing anchors. No change to authoritative inspection countdown/penalty scheduling, manual/hardware duration, BLE-derived timing, Nearby timing, round barriers or idle-timer ownership. The mounted callback test includes a 1.234 s stop at both precision settings and a 1.237 s stop without any live tick. Local Battle shares the display mechanism and is covered by mounted mixed-input/barrier tests, not a separate callback baseline. Fewer callbacks are fewer opportunities for main-thread state mutations; there is no paired process CPU, frame-time or energy figure.
- **Settings:** Move the same fetched solve observation and global calendar-day streak into the actual Timer-preview subtree. Root Sessions observation, preference state and navigation remain. The preview reloads on inserts/deletes and stays global when a solve moves between sessions. Opening the preview still needs its own history; the count reduction applies to root Settings only and does not measure RSS or entry latency.
- **Recognition Trainer:** The elapsed label owns a one-second timeline while active and not finished; its formatter and styling are unchanged. The summary uses the end-action timestamp. Reset supplies a new start and clears the end; inactive scenes do not own a periodic timeline. No changes to question construction, case ordering, weak-review classification, progress writes or result selection. The count measures actual parent evaluations, not the number of lazy destination closures evaluated or end-to-end trainer latency.

## Startup: real persisted-event path, isolated store

Five separate process launches with real FTO generation and an isolated store seeded before the production reservation lookup, at a stable restored session UUID. The Cards scramble passed the FTO notation check and Timer input was hittable. The scramble text becoming visible in Cards exercises the paired publication path; it is not a pixel digest or first-compositor-frame measurement. The fixture makes the launch reservation eligible but does not separately measure its take or prove the hit rate. The scanner starts before XCTest's launch request, includes XCTest launch/quiescence and AX polling, and is not the Apple process-only launch metric.

- Launch call wall time: 4276 / 2944 / 3079 / 3022 / 2917 ms (median 3022 ms).
- Visible valid Cards target: 5400 / 4099 / 4256 / 4180 / 4083 ms (median 4180 ms).
- The first process in the batch was slower; OS/runtime caches are warmer on later process launches. These are not reboot-cold samples and were not deterministic solver seeds.
- Persistence loads and language is registered before root mount; eligible reservation starts one event-specific consumer early on the FTO delivery queue. Root tab deferral and separate Broker restoration are preserved. Prewarm dispatches native/resource work off the main actor; that dispatch is not evidence that native initialization blocks FTO. Cards commits the pair only after preparation. No new scheduling change retained without attribution. Native TNoodle is unavailable on this simulator; its readiness and the physical first-frame interval cannot be inferred from these measurements.
- Post-run simulator log retrieval did not recover the opt-in per-stage trace. Root/first presentation, raw text generation and diagram completion therefore cannot be separately timed from the saved launch samples. The two reported intervals are host-observed launch return and valid Cards publication, not those internal stages.

## Glass title origin: preserved assertions

All three named cases ran. Beijing warmed long Glass failed at 1.566 pt and Makati warmed Glass failed at 1.097 pt; the separate Makati venue/existing-rows case passed on this run. Neither threshold nor fixture was changed.

The Beijing anchor started at -120.94 pt in window coordinates with its cell at -140.67 pt. Viewport, cell and scroll presentation drift were all zero, and no debug geometry writes were recorded. Both direct title and relative measurements agreed. The hierarchy included a native Glass interaction view and hosting content, and the 157.87 ms maximum sample gap limits attribution to a particular animation frame. A settled Makati screenshot confirms the normal visible hierarchy but cannot demonstrate intermediate glyph movement. This evidence rules out measured viewport motion in the captured Beijing run; it does not prove a simulator-only effect or an invalid assertion. No production or test correction is justified. Preserve the failures as separate UI verification debt.

## Changed files

- Production: `CubeFlow/Views/iPhone/TimerTabView.swift`, `CubeFlow/Views/iPhone/SettingsTabView.swift`, `CubeFlow/Views/iPhone/Algs/AlgTrainerAndSearchViews.swift`.
- DEBUG-only observation: `CubeFlow/Views/Shared/AppExperienceTrace.swift`; Simulator-only DEBUG FTO launch fixture in `CubeFlow/CubeFlowApp.swift`.
- Focused tests: `CubeFlowTests/TargetedPerformanceTests.swift`, `CubeFlowUITests/TargetedLaunchReadinessTests.swift`. Existing solver and Glass assertions are unchanged.
- Documentation: this report and `ROADMAP.md`. FTO experiment scripts and logs remain in the ignored evidence directory. No prior reports, personal schemes, assets or unrelated work were replaced.

## Test evidence and reproduction

- `baseline.xcresult`: 5 passes (3 mounted measurements, 1 five-launch FTO case, 1 Glass case) and 2 failed Glass cases, no skips, 169.402 s result span.
- `focused.log`: initial compilation failed before tests due to a malformed edit at the preview call site; the closure/mount syntax was corrected without changing the intended fetch ownership.
- `focused-corrected.xcresult`: 25 app XCTest passes and 3 native Timer UI passes, zero failures/skips, 469.174 s result span. UI timings were 97.042 s (digits and blank touches), 137.512 s (dynamic upper area/header controls), 78.330 s (Cards/Classic inspection Exit). Checks include the seeded original FTO corpus, exact stopped times with and without live updates, preview inserts/deletes/moves, mounted trainer updates, Smart Cube re-entry, mixed Battle inputs and exact scramble ownership across saves.
- `final-regression.xcresult`: full bounded app target on the same production revision, **944 XCTest + 363 Swift Testing passed**, 8 skipped, 0 failed, 877.480 s result span. Skips were two opt-in timing cases for the unchanged FTO engine, one real-provider probe, and five unsigned Keychain entitlement cases. Local Battle's mounted independent start/finish/barrier regression also passed. This was not a full UI target run.
- The first unsigned generic Debug build passed and its bundle specifies `MinimumOSVersion=15.0`. It exposed a new isolation warning from the DEBUG-only inspection tick counter in the Foundation Timer callback. The counter was not used by the measurement and was removed; inspection scheduling, the clock, and Release behavior were unchanged.
- The narrowly repeated cadence regression passed after the probe-only change (`final-cadence.xcresult`, 1 pass, 4.220 s case). It reproduced 89 thousandths callbacks and observed 91 hundredths callbacks in about 1.5 s, with the same saved precision and zero post-stop callbacks. The production revision did not change after the full app regression.
- Final unsigned generic iOS Debug rebuild (`final-generic-no-counter.log`) passed without the new isolation warning. Minimum OS 15.0 was verified in the generated bundle; no iOS 15 runtime was tested. Existing TNoodle privacy evidence and App Intents metadata warnings remain. Localization syntax passed for all 79 tracked resources; no resources changed. `git diff --check` and new-file whitespace checks passed.
- `build/targeted-nov18/test.sh` records the explicit simulator, DerivedData, mock conditions and bounded runner. The full scope is `-only-testing:CubeFlowTests`; the three retained Glass cases were scoped individually, not mixed into unrestricted UI testing. `final.sh` serializes the final regression and generic build. See the raw logs for exact expanded commands.
- Test diagnostics have included simulator-native hosting, QoS, WebKit/RunningBoard messages and failed `simctl` diagnostic collection; distinguish these from test assertion failures. Do not infer physical appearance, BLE behavior, CPU/energy, device compatibility at runtime or end-to-end time improvements from green simulator tests.

## Follow-up boundaries

- Physical FTO waits, thermal behavior, refresh-rate presentation, and energy are unverified. Measure actual request phases and active/idle CPU or power before changing search/table ownership or animation cadence again.
- Core Data fault allocation costs need measured retained-memory consequences before considering a different write architecture. Do not interpret the registration numbers as resident megabytes.
- For startup, persist separate launch, root, generation, diagram and compositor timestamps in an authorized capture before changing scheduling. For the Glass cases, use a synchronized visible title/ancestor-layer capture to distinguish local native presentation from actual glyph drift. Neither issue justifies relaxing assertions or adding geometry compensation.

## Final repository state

`main` at `8484a742`; 0 ahead / 0 behind the locally tracked `origin/main`, no fetch. Empty index. The preserved dirty tree contains 25 modified tracked files, one pre-existing tracked deletion, and 27 untracked files. The unrelated tracked diff matches the starting snapshot; the earlier FTO engine is byte-identical to the snapshot for this goal. No task test, build, or benchmark process remained. Nothing staged, committed, pushed, tagged, installed, archived, uploaded or deployed.
