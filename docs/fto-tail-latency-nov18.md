# FTO tail latency investigation

Status: safe local improvements implemented and locally verified, including the
full bounded app regression and unsigned generic Debug build. Physical reports of
occasional 10-second-or-longer waits remain unresolved. No physical device was operated.

## Baseline and methodology

Baseline: `8484a742` plus the existing November 17 maintenance work. Preserve the earlier chart, Algs progress, 2x2 checkpoint and WCA parser optimizations. Evidence is retained under `build/whole-app-fto-nov18/`, not mixed with earlier release benchmarks.

Two environments were measured separately:

- Standalone macOS JavaScriptCore, Apple M2 Pro, macOS 27.3 (26C5035r), Swift harness compiled with `-O`. It evaluates the actual production JS and injects diagnostic exports only in its private source string. A 240-second between-request budget, maximum 256 requests, incremental start/complete records; the later coordinate/pruning experiments additionally had a 300-second external watchdog.
- App-hosted arm64 iPhone 17 Pro simulator, iOS 26.5 (23F77), Xcode 27.2, unsigned Debug with Broker mocks, serial tests. Baseline and optimized JS each run 200 identical seeds with a 150-second between-request budget. No concurrent benchmark or build during the paired samples.

The benchmark substitutes a deterministic LCG for `Math.random` only in its JSContext. Production randomness is unchanged. Source `mathlib.setRandomGen` ignores its argument and selects Math; supplying a seeded callback alone would not reproduce these targets. The existing Swift callback is therefore not the generator actually used by this solver. This observation does not establish inadequate distribution.

Samples include source-side target state, draw count and phase times in the macOS harness. The iOS timing harness logs each seed before generation and each result afterward. Exact same-seed scramble equality was checked for all 200 iOS pairs. A separate corpus tests state and random draws as well. These are computation measurements, not physical BLE, energy, pool throughput or process-launch measurements.

The macOS wall interval includes target-state interpretation and JSON/Swift bridging after generation; phase times isolate search. The iOS interval includes the generation call and string conversion, not the subsequent golden-state checks. Comparisons are within each matched harness only.

Baseline source SHA-256: `72eaaef1ac32c6dd9701a83554041ccacb5761e3977b85992cf5031fe7da7bef`.
Retained engine SHA-256: `02d496484de2ca9f62d42b924a2efe8ab9fc01fe5800892b6ee550999644664b`.

## Complete inspected production path

1. CubeFlowApp initializes persistence/language and queues general generator/resource prewarming. An eligible restored session can reserve exactly its initial event/context while SwiftUI mounts.
2. Timer requests event/session-owned generation; FTO uses a separate serial delivery queue, not the native TNoodle queue.
3. `FTOGenerationPool` consumes a four-entry FIFO. Two queue-confined JSContexts lazily initialize separate move/pruning tables. Stored plus in-flight work shares the capacity bound. An empty consumer joins pending work; failures do not spin. State interpretation has its own context/queue.
4. JS samples permutations/orientations, then searches three phases. Candidate phase 1 feeds the expensive joint edge/center phase 2 and the final phase-3 finish. It remains random-state generation, not a random-move replacement.
5. Timer joins its matching one-slot prefetch or consumes a completed payload once. Cards prepare a matching diagram before atomically committing context/text/diagram. A solve freezes its immutable assignment.
6. Request tokens, context/session/device/connection ownership and prefetch IDs reject stale publication. Previously that check occurred after unnecessary diagram preparation; this pass moves the same ownership check ahead of WebKit allocation and checks it again when the preparation task starts and finishes.
7. Already-started synchronous search is not cooperatively canceled. The change does not abort a difficult state, resample it, change the reserve, or introduce additional speculative generation.

## Direct-engine distributions

macOS baseline completed 216 samples; 40 planned requests were unstarted at its budget. No started request was censored, no failures. Retained no-copy candidate completed 225, with 31 unstarted; compare only the 216 common seeds below. All common scrambles, 72-sticker states and random draw counts match exactly.

| Metric, ms | Before | After, same 216 seeds |
| --- | ---: | ---: |
| First generation | 2147.374 | 2165.689 |
| First subsequent warm request | 272.426 | 256.078 |
| Minimum | 49.370 | 47.142 |
| Mean | 1114.465 | 1048.917 |
| P50 (nearest rank) | 745.329 | 705.226 |
| P90 | 2339.637 | 2233.907 |
| P95 | 3599.607 | 3327.425 |
| P99 | 5631.367 | 5359.276 |
| Maximum | 6517.133 | 6129.204 |
| Population standard deviation | 1133.905 | 1067.720 |

Paired mean reduction: 65.548 ms, 5.88%. The single first-generation measurements include table initialization but exclude source evaluation; they do not show a reliable cold-start improvement. Full-run statistics and paired comparison are preserved in `before-summary.json` and `comparison-no-copy.json`; do not substitute the candidate's larger unpaired sample set.

| Strictly above threshold | Before count / 216 | After count / 216 |
| --- | ---: | ---: |
| 100 ms | 200 (92.59%) | 199 (92.13%) |
| 500 ms | 143 (66.20%) | 137 (63.43%) |
| 1 second | 84 (38.89%) | 81 (37.50%) |
| 3 seconds | 15 (6.94%) | 12 (5.56%) |
| 5 seconds | 5 (2.31%) | 3 (1.39%) |
| 10 seconds | 0 | 0 |

### App-hosted iOS simulator: 200 identical seeds per version

| Direct generation, ms | Before | After |
| --- | ---: | ---: |
| First generation | 378.406 | 348.731 |
| Minimum | 7.628 | 7.509 |
| Mean | 130.271 | 115.437 |
| Median | 92.121 | 81.757 |
| P90 | 274.282 | 249.380 |
| P95 | 417.197 | 379.180 |
| P99 | 577.434 | 535.915 |
| Maximum | 706.976 | 626.186 |
| Population standard deviation | 127.467 | 113.156 |
| Above 100 ms | 94 (47.0%) | 83 (41.5%) |
| Above 500 ms | 6 (3.0%) | 4 (2.0%) |
| Above 1 / 3 / 5 / 10 seconds | 0 at each threshold | 0 at each threshold |

Mean reduction 14.834 ms (11.39%); median 10.364 ms (11.25%); P95 38.017 ms (9.11%). No started sample was incomplete; all 200 completed in each run. The environments differ substantially; neither pooling their distributions nor attributing the difference to a particular JIT/entitlement policy is justified by this experiment.

## Pathological states and rejected candidates

Seed 5924192 took 6517 ms, including 6476 ms in phase 2; phase-1/final search were 37/2 ms. Other reproducible warm examples include seed 3620154 (~5140 ms, ~5100 ms phase 2) and seed 4876902 (~4230 ms, ~4190 ms phase 2). These demonstrate a computational contributor independent of UI or queue waiting. They do not explain every physical outlier or prove a 10-second upper bound.

Excluding the first cold sample, the baseline's 215 warm states group as follows.
These are observed selected phase-2 solution lengths, not a sampling policy or
permission to reject expensive states. `solvePhase2` runs multi-source iterative
deepening over its generated candidates, with an upper bound of 25; the selected
length is associated with cost, not an independent proof of node count.

| Selected phase-2 length | Warm states | Median total ms | Maximum total ms |
| --- | ---: | ---: | ---: |
| 9 | 1 | 49.37 | 49.37 |
| 10 | 3 | 56.42 | 63.06 |
| 11 | 13 | 87.02 | 155.85 |
| 12 | 57 | 275.45 | 1302.22 |
| 13 | 120 | 1029.54 | 3185.93 |
| 14 | 21 | 3599.61 | 6517.13 |

The optional benchmark-only node-counter mode compiled and completed four seeds
per engine, with zero failures, timeouts or incomplete starts. All node counts,
scrambles, states and draws matched exactly before/after. These are recursive
IDA visits (including pruning checks), not allocations or physical instructions.

| Seed / case | Phase-1 visits | Phase-2 visits | Phase-3 visits | Instrumented total ms before / after |
| --- | ---: | ---: | ---: | ---: |
| 2468135, cold tables | 35212 | 56337 | 2826 | 2153.683 / 2247.625 |
| 10532268, fast warm | 33129 | 13141 | 795 | 48.715 / 57.768 |
| 5924192, worst baseline | 33762 | 11318418 | 7963 | 6708.086 / 6944.133 |
| 4876902, slow warm | 33449 | 7246628 | 931 | 4268.720 / 4223.193 |

The worst state visits about 861 times as many phase-2 nodes as the fast state.
This supports the search-depth diagnosis, while identical counts strengthen the
allocation-only traversal-preservation evidence. Instrumented timings are mixed,
not a claimed speedup: the counter changes the hot loop, and four samples cannot
replace the 200/216-state uninstrumented comparisons. Raw evidence:
`nodes-before.jsonl`, `nodes-after.jsonl`. The compiled optimized harness and both
runs finished sequentially before the final regression, with no concurrent build.

| Candidate | Completed / budget-unstarted | Paired result | Decision |
| --- | --- | --- | --- |
| Remove redundant coordinate clone | 225 / 31 | 216 exact; mean 1048.917 ms | Retained; callbacks are immutable-input |
| Also reuse solution-path pairs | 226 / 30 | 216 exact; mean 1046.917 ms | Not better enough than simpler change; not applied |
| Also reuse coordinate scratch buffers | 222 / 34 | 216 exact; mean 1066.179 ms | Not faster than simpler change; not applied |
| Expand phase-2 pruning one depth | 233 / 23 | 216 exact; mean 994.213 ms | Cold cost increased 2147 to 2974 ms; not applied |

No experiment timed out a started request. Full logs retain the budget-unstarted counts, not fictitious fast samples. Thousands of expensive standalone generations were not practical within the bounded pass. The retained change removes only `idx.slice()` in the hot search loop; all three move callbacks return newly allocated coordinates. Search order, pruning, RNG draw order, candidate selection and notation are unchanged.

The corpus in `CubeFlowTests/Fixtures/fto-search-baseline.json` retains early and worst baseline seeds. `FTOSearchEquivalenceTests` checks exact scramble/state/draws and inverse return to solved, supplementing existing independent geometry vectors. It is not an independent proof of scramble distribution; exact traversal and draws provide the preservation argument for this allocation-only patch.

## Pool and mounted readiness

`fto-pool.log`: 41 Swift Testing cases in three suites passed, including bounded producers/failure recovery, real reserves, independent state vectors, and sustained delivery. One cold production pool take: 419.388 ms; four warm takes maximum 0.024 ms; exhausted take 63.527 ms; 24 paced requests at 100 ms intervals had median 0.025 ms, maximum 105.009 ms, observed 8.582 deliveries/s including pacing. Thirty returned values were distinct and valid. These are one unseeded simulator observation, not a paired speedup or unconstrained throughput.

`mounted-schedule.log`: actual mounted Cards Timer with real generator and actual WebKit diagram preparation. First matching text/diagram 2531.675 ms from mounting, not process startup. Twenty-four Next observations included eight deliberately awaited ready-prefetch hits (<1 ms) and sixteen rapid pending-prefetch cases (~393-452 ms). Six rapid calls during each pending request joined the same prefetch. Event and session changes returned a valid FTO pair; starting a solve preserved its exact diagram/scramble/session assignment.

`mounted-final.log`: same behavior after early stale rejection; first pair 758.980 ms in an already warm test host, not comparable cold startup. Ready replacements remained <1 ms; pending cases reached 742.586 ms. No claim that the first pair improved by 70%: prior tests warmed the shared pool, resources and WebKit. Eight ready hits in 24 requests is a deliberately constructed stress workload, not a natural user hit-rate estimate.

All 24 measured Next requests completed in each mounted run. The printed delivery arrays have 30 completions against 31 scheduled generations: one background prefetch was still outstanding at reporting/teardown, not included as a zero-time success. These arrays are diagnostic observations, not complete generation-latency distributions; use the fully accounted direct-engine batches for percentiles. No Next request hit the mounted test's 15-second failure boundary.

A deterministic obsolete-session test failed before the guard (1 stale response allocated 1 diagram WebView) and passed after it (1 stale response allocated 0; current session still produced exactly 1 matching diagram). This proves eliminated unnecessary renderer creation, not a quantified memory/latency reduction. Already-started render tasks still finish; the guard prevents later stale publication, not cancellation of an active WebKit operation.

## Reproduction and remaining acceptance

- Compile `Scripts/benchmark-fto-jsc.swift` with the installed Xcode's `swiftc -O`, run each engine consecutively with `256 240 label`, summarize with `Scripts/summarize-fto-benchmark.py before.jsonl after.jsonl`.
- For app-hosted paired generation select `FTOSearchEquivalenceTests` through the bounded runner, with `TEST_RUNNER_CUBEFLOW_FTO_LATENCY=1`; the baseline snapshot must exist at the documented ignored path. Ordinary regression skips the two opt-in latency methods but retains correctness.
- `WholeAppContinuationPerformanceTests` exercises mounted production generation, diagram pairing, rapid demand, session/event switching and obsolete response allocation. `PhysicalAcceptanceCorrectionTests`, `DepthPassTests`, `DepthCorrectionTests` cover the existing pool and independent model.
- Queue/engine DEBUG timings are separate from mounted text/diagram latency. The test observer wraps actual generation but bypasses the app-init launch-reservation consumer; that consumer has separate deterministic tests, not a new process-cold FTO measurement.
- On hardware: record genuine process-cold FTO, warm first demand, sustained practice, rapid Next and session/event switches; collect request/queue/engine/diagram/activation timings together and retain every >1/3/5/10-second request. Check assignments and diagram identity, thermal behavior, idle CPU and energy.
- Remaining uncertainties: real-device runtime policy, physical tail frequency, OS scheduling/thermal effects, exhaustive search-state distributions, native TNoodle comparisons, persistent-session process startup, cancellation queue delay and measured RSS/energy. Four seed-level node profiles do not settle those questions. No end-to-end physical improvement or resolution is claimed.
