# CubeFlow Roadmap

This is CubeFlow's durable product and engineering planning reference, reconciled against the current local worktree on 2026-10-05. Historical hardware evidence is retained below. Preserve implemented behavior; revisit priorities after each release. Documentation is not authorization to implement or deploy.

**Current acceptance:** The owner has accepted WCA OAuth, the implemented Smart Cube work, the Rust scramble migration, native scramble diagrams, the FMC workspace, and the B3 native Notes controls. This does not mark future Smart Cube analytics complete, remove diagram fallbacks, or clear Rust distribution obligations. Nearby Battle multiplayer physical acceptance is pending the planned competition test. MBLD development is deferred until the final development iteration.

**Historical closeouts:** The [November development closeout](docs/development-closeout-nov13.md) records Inspection Exit, Smart Cube inspection re-entry, Data/Sessions, and earlier verification boundaries. Competition Filter rapid reopen remains deferred. The [WCA and Battle closeout](docs/wca-recovery-battle-nov16.md) records the earlier WCA recovery investigation and accepted local shared-scramble behavior, not the pending Nearby Battle multiplayer test.

**Timer and Battle:** [Keep Screen Awake](docs/keep-screen-awake.md) is implemented in Settings and defaults to on. It applies only while an eligible iPhone scene is active. Physical auto-lock acceptance is pending.

**Language:** [System Default](docs/system-language.md) uses the native app language when there is no saved in-app override. Existing explicit choices are preserved. Physical iOS language-setting acceptance is pending.

**Scramble engine:** The [Rust migration](docs/rust-scramble-engine.md) replaces Java/Graal and JavaScript FTO generation with unmodified tnoodle-rs 0.1.1. Swift Fast 4x4, historical diagrams and C++ Smart Cube Guidance remain separate. Acceptance of the migration does not verify every older runtime or clear release compliance.

**Post-Rust Timer pipeline:** [Mounted simulator results](docs/post-rust-scramble-pipeline-optimization.md) record the initial native diagram and Timer changes. The Cards surface stays mounted while loading, the Statistics Card opens Data, and supported solve/statistics detail screens copy plain text. Histogram Copy was removed in follow-up polish. Native drawings use the existing notation interpreter and retain applicable fallbacks.

**FTO label polish:** Native FTO labels use Apple's system font with a modest size increase. The same-size Light and Dark simulator comparisons preserve all eight labels, geometry, and sticker colors. Physical visual acceptance of this typography change is pending.

## Product Boundaries And Planning Status

**Implemented/accepted foundation:** Timer customization, numeral presentation, Data/provenance, Explore home and focused Competition/Rankings/Records/Recent Records destinations. Smart Cube Phases 0-2 retain checkpoint `1844425d` and the physical evidence below; current Phase 3-6 foundations are described in the current status section. Do not rebuild accepted UI, event-icon alignment or device behavior.

**Near-term engineering:** physically/manual validate the new 1.0 Data/PB/content/FTO/backup corrections, then deepen authoritative Competition Detail, reminders and a WCIF-first Competition Day dashboard. Smart Cube Phase 7/8 and regional Live are research/design only, requiring explicit implementation authorization. P0-P3 are priority/topic labels, not a sprint schedule.

**Implemented, pending physical validation from this pass:** restored solve hierarchy/native selection/Move confirmation, precise Select to Here, persistent PB plus bounded confetti, stroke-safe diagrams, native backup telemetry preservation, and first-class FTO practice workflow. Algorithm content is expanded, not a redesigned trainer. See [closeout evidence](docs/1.0-depth-closeout.md).

**Planned product work:** Competition Day/reminders, private sync, deeper training and public Explore content/Weekly. **Long-term direction:** shared rules/session semantics, Community, cross-platform clients and advanced analytics. **Exploratory:** proximity UX, richer social discussion and rolling video capture. None becomes the next sprint by being listed here.

Current iPhone tabs: **Timer | Data | Alg | Explore | Settings**. Competitions remains its established focused destination under Explore, not a discarded feature.

**Focused 1.0 correction:** Default Rain PB emitters, Data metadata spacing, canonical case/shared-progress normalization, PBL/EP parity children, independently generated OBL/CSP references, conditional probability/Square-1 slice organization, palette-aware cached state diagrams, Thin/Thick, measured Timer scroll bounds, FTO four-entry reserve and root StoredColorData isolation correction are implemented. See [scope, sources, tests and compatibility findings](docs/1.0-depth-correction.md). Physical validation and curated algorithm permissions remain gates; iOS deployment stays 15.0, with 13 feasibility not established.

| Destination | Responsibility |
| --- | --- |
| Timer | Solving and activity execution |
| Data = Me | Personal solves, sessions, averages, records, graphs and later Smart Cube analysis |
| Alg | Learning and training |
| Explore = Everyone | Implemented public competitions/rankings/records discovery; later public stats, Weekly, Community and appropriate challenges/battles |
| Settings | Configuration |

Keep customization strong but Automatic/default behavior useful without configuration. Prefer native SwiftUI/system behavior; do not expose settings for every decorative detail.

## P0 - Competition Day

### My Competition Dashboard

**Why it matters:** At a competition, the highest-frequency task is checking the next assignment and the latest result. Requiring repeated navigation between the WCA site, WCA Live, and Competition Groups is slow and error-prone when the user is preparing to compete or staff.

**Product direction (planned):** Add a competition-day dashboard to My Competitions under Explore. Competition Detail owns general information and contextual Live; My Competition Day owns the user's next assignment/role, not another standings destination.

- Identify the signed-in competitor with the WCA profile `wcaId`.
- Load the selected competition's public WCIF and match the user's assignments.
- Show the next assignment first: event, round, group, role, station, room, start time, and end time.
- Show today's complete personal schedule, including competitor, judge, scrambler, runner, and other assignment codes.
- Show live personal results from WCA Live when the competition is available there.
- Refresh on foreground entry and with pull-to-refresh; retain the last successful snapshot for poor venue connectivity.
- Keep links to Competition Groups, WCA Live, and the official competition page as fallbacks.
- Clearly label scheduled data as provisional and show its last refresh time.

**Data strategy:** Competition Groups documents that it presents assignments stored in WCIF. CubeFlow should consume WCA WCIF directly rather than scrape or depend on Competition Groups' UI.

**Sequence and source boundaries:** authoritative detail depth first, then availability-aware reminders/Live Activities, then the WCIF-first personal dashboard. Preserve existing WCA Live GraphQL/realtime behavior. Modern CubingChina Live is implemented; see [round progress and advancement](docs/cubingchina-live-progress-nov02.md) for current evidence and provider limits. Keep official results, provisional Live scores and scheduled assignments distinct, with provider IDs, cache age and offline snapshots. The personal dashboard and reminders remain planned.

**First release completion criteria:** A signed-in user can open an upcoming or active competition and see their next group and latest result without leaving CubeFlow.

### Other Planned Competition Work

- Preserve implemented WCA Live/official result presentation; deepen source reconciliation, regional province/registration-stage filtering and local detail only with verified data contracts.
- Preserve the current browser's Large Title, context/subtitle/count, Map, Filter and full list. A future Explore layer leads into this destination, not a cluttered replacement.
- Keep WCIF/WCA Live dashboard planning above and existing accepted Competition UI intact.

**Competition Map (exploratory):** Audit the existing Map, markers and clustering, zoom behavior, competition statuses, list/filter coordination and preview cards before choosing changes. Consider date/region/event filters and nearby discovery alongside measured loading and rendering costs. Preserve working map behavior; these are candidates, not a list of confirmed defects.

## P1 - Reliability And Release Readiness

### Data Tab Navigation Stability

**Why it matters:** Time, Average, and Record are core daily surfaces. A toolbar segmented control that shifts, clips, or becomes unreliable makes the main solve history feel broken.

- Replace geometry-derived toolbar sizing where a stable native layout is possible.
- Verify Time, Average, and Record in every supported language and Dynamic Type size.
- Verify selection mode, graph actions, rotation, sheets, and iOS 26/27 navigation transitions.
- Add a focused regression checklist before release.

**1.0 closeout:** relationship-only solve Move, provenance presentation, direct/native selection and visual-boundary range tests are implemented. The physically ineffective hold/drag bridge is omitted rather than maintained as fragile gesture infrastructure. Rows restore an independent number column and prominent time; PB semantic value color remains separate from blue/orange celebration. New visual behavior still needs device/Dynamic Type/VoiceOver acceptance.

### iOS 26+ Horizontal Selector Liquid Glass Unification

**Why it matters:** Previously independent horizontal selector styles needed a common native Liquid Glass language instead of mixed custom fills/materials/edge blur.

**Status:** Implemented. Horizontal peer selectors now share one availability-aware style: native Liquid Glass on iOS 26+, with their existing appearance retained on earlier systems.

**Established design constraints (maintenance, not a new migration):**

- Preserve the shared horizontal selector component/style that owns availability checks, shape, spacing, selection state, animation, and feedback.
- On iOS 26 and later, use native SwiftUI Liquid Glass APIs, including `GlassEffectContainer`, interactive glass, native glass button styles where appropriate, and system-supported morphing rather than custom blur or material simulation.
- On earlier iOS versions, preserve the existing selector appearance and behavior. Do not spend additional time polishing the custom Competitors separator-edge blur solely for the fallback.
- Do not apply glass indiscriminately to read-only badges, status tags, table headers, date tabs, or horizontal data tables. This shared style is limited to interactive capsule/segmented selection controls.
- Verify light/dark appearance, Reduce Transparency, Dynamic Type, localization width, VoiceOver, selection feedback, rapid switching, and horizontal scrolling before replacing existing styles.

**Original audit scope, retained as regression coverage rather than unfinished feature work:**

- `AlgTabView`: all three hybrid subset selector contexts originally using duplicated `hybridSubsetPicker` / `hybridSubsetCapsule` implementations.
- `WCAMyResultsView`: the horizontal event selector in Results.
- `CompetitionTabView`: `CompetitionDetailTabStrip`, the Competitors event selector, and the Cubing China schedule event selector.
- Native segmented controls with custom surrounding surfaces in `DataTabView`, `CompetitionTabView`, and `AlgTabView`: preserve intended surfaces without duplicating system Glass or adding conflicting chrome.
- `TimerLocalBattleView`: retain coverage for event and handicap selectors where they function as peer capsule choices rather than menus.

**Maintenance invariant:** Every interactive horizontal capsule selector uses the shared abstraction; iOS 26+ receives native system Glass without custom blur/tint simulation, earlier systems retain their current fallback, and no page contains a one-off availability branch for the same selector pattern.

### Performance And Energy Follow-up

**Why it matters:** Previous hangs were reduced substantially, but sustained High Energy Impact still affects battery life and confidence during competitions.

- Post-v0.16.1: reduced chart history computation, repeated Algs progress decoding, 2×2 guidance checkpoint work, and WCA profile HTML parsing. See the [benchmarks and closeout](docs/post-0161-performance.md) for scope and verification.
- 2026-11-18: grouped SQLite session counts measured 3106.14 → 33.76 ms median for 256 sessions / 161,000 solves; FTO allocation-only search change measured 417.20 → 379.18 ms P95 across 200 simulator states. Obsolete Timer responses no longer start diagram rendering; schedule labels reuse a formatter per build. Full app regression passed (940 XCTest + 363 Swift Testing; 8 skips), unsigned generic Debug build passed, and mounted 100k SQLite workflows passed separately. See the [whole-app evidence](docs/whole-app-performance-nov18.md) and [FTO investigation](docs/fto-tail-latency-nov18.md). Physical FTO waits of 10 seconds or longer remain unresolved; large-session insertion/fault registration and real-device energy still need profiling.
- [Targeted November 18 follow-up](docs/targeted-performance-followup-nov18.md): align solo/local Battle live presentation with display frames while keeping stop timing independent of rendering. Root Settings no longer observes solves for its nested preview; Recognition Trainer elapsed updates no longer invalidate its parent. SQLite inverse assignment was confirmed to register existing solves as faults, not realize them; no write-path change. Both further FTO solver candidates were rejected on measured trade-offs. Startup and Glass evidence are recorded without claiming a physical fix.
- Extend large SQLite measurements to mounted history/selection/backup workflows; measure first scramble readiness and real-device rendering/idle energy before further persistence or background scheduling changes.
- Re-profile tab switching and idle behavior on device.
- Eliminate remaining repeated main-thread view recomputation.
- Confirm no Core Data context is retained or disposed from the wrong executor.
- Set measurable idle CPU and tab-switch latency targets.
- Known cold-launch debt: initial scramble plus diagram can take roughly three seconds to become ready. Profile later; do not mask it by compromising timing correctness.

### Settings And Appearance Discoverability

**2026-11-17 maintenance:** The [current Settings inventory](docs/settings-information-architecture-audit.md) maps navigation, preferences, and editor reuse. Settings Search, the redesign, and the Interactive Appearance Editor are not implemented. Use the [bounded test policy](docs/test-infrastructure-stabilization.md) for follow-up work; the repeating launch screenshot template was retired and known acceptance gaps remain tracked there.

**Direction, not finalized information architecture:** Review category hierarchy, grouping and ordering so important customization is easier to find. Improve setting descriptions and previews. Consider searching both setting names and descriptions. Keep native iOS presentation and interaction.

**Interactive Timer editor (proposed):** Start with a representative Timer preview and use subtle gray outlines to indicate editable elements. Tapping an element should open its corresponding controls and show changes live, then return to the full preview. Explore focusing or enlarging the selected element to make space for editing. Audit existing property ownership before design; offer font, size, weight and color only where supported. Consider retaining conventional settings as an alternative. Layout, presentation and transitions are open; prefer native controls and animations.

### Onboarding And Feature Discovery

- **First launch (planned):** Introduce CubeFlow and its major capabilities through a lightweight native experience. Do not require sign-in or device setup just to learn or start using the app.
- **What's New (planned):** Highlight relevant features after updates. Consider version-aware presentation rather than showing it after every build, and revisiting previous introductions from Settings.
- **Feature Badge V1 (implemented):** Blue NEW is on Settings > Timer > Keep Screen Awake. Purple BETA is on Settings > Connected Devices and its Smart Cube and Smart Timer feature entries, not on individual devices.
- **Contextual discovery (exploratory):** TipKit or comparable lightweight tips where they genuinely help. Consider a shared feature-discovery model or registry only after the surface and lifecycle requirements are clear.

**Feature Badge V1:** Native noninteractive tinted regular Liquid Glass on iOS 26+, with matching Soft Fill on iOS 15–25. Visible NEW/BETA labels remain uppercase English; spoken status is localized. NEW stays through bug-fix, maintenance and performance updates. When a release introduces the next batch of features requiring NEW, the developer replaces the previous NEW placements manually. BETA stays until explicitly removed. Neither badge expires automatically. See the [V1 closeout](docs/feature-badges.md). Onboarding, What's New and contextual discovery remain separate.

### Competition Data Resilience

**Why it matters:** Competition pages combine WCA, WCA Live, and regional sources that may be slow or temporarily unavailable at a venue.

- Standardize cache age, refresh, stale-data, and offline states.
- Preserve the last successful competition-day snapshot.
- Surface source-specific errors instead of generic empty content.
- Detect loss of connectivity before starting uncached requests and show an explicit offline state instead of an indefinite loading indicator.
- Keep cached competition pages usable offline, label stale content clearly, and provide a native retry action when connectivity returns.

## P2 - Smart Cube Usability

### Current Project State (2026-10-05)

- **Phase 3-6 foundations implemented in the existing local worktree:** genuine 2x2/3x3 Virtual Cube presentation, layer animation/material work, Timer-owned Combined lifecycle/readiness, Observation, solve-owned reconstruction, 2x2/3x3 Replay and raw TPS. Prior user-reported physical acceptance is frozen; this pass did not revalidate BLE or change these protocols/lifecycles.
- **WeiPo V5 AI 2x2:** physically verified native A3/reference tracking and A5-to-A3 presentation are preserved. Do not reopen a speculative physical six-face mapping or equate the anchored corner, native sticker frame and AB orientation. GAN 251 software support is not blanket hardware certification.
- **Many Connected, One Active / background BLE / saved-device identity and Auto-Connect:** existing implementation retained. Saved devices, connected sessions and the selected active consumer remain separate; no new parallel owner.
- **Final Gyroscope Following / WeiPo AB-driven hand orientation:** deferred. Replay's retained yaw/temporary peek and canonical movement truth are not permission to implement visual gyro following.
- **Phase 7/8:** [repo-specific design completed](docs/smart-cube-phase7-8-design.md), production implementation not started. Existing raw move counts/TPS must not be relabelled as completed phase analytics.

### Historical Phase 0-2 Checkpoint (2026-09-06)

- **Phase 0: complete.** Existing afedotov-based GAN/MoYu BLE protocol foundation, packet/history recovery, normalization into canonical moves/state, Virtual Cube tracking, and Bluetooth Timer support. Do not rebuild discovery or protocol detection.
- **Phase 1: complete.** State-based scramble progress; completion enters Ready/Inspection, and the next physical move starts timing. The final scramble move is excluded. Physical solved state completes and automatically saves the solve. Manual Entry remains independent. Collapse/Trail transitions and URF orientation are physically validated; freeze URF.
- **Phase 1.5: complete.** Consumer Device Identity is layered above protocol detection. Preserve verified GAN mappings and honest generic MoYu identity when model discrimination is unreliable. Current Move Highlight follows the authoritative verifier token index; preserve its validated customization.
- **Phase 2A: complete; physically validated checkpoint.** Canonical deviation trail inversion guarantees immediate Recovery; same-axis/opposite-face simplification reduces it. Bounded BFS is an optional <=3 HTM shortcut, not the recoverable-deviation limit. It runs off MainActor with cancellation and epoch/version/source-state checks. Ordered move-plus-corresponding-facelet publication preserves rapid turns. Genuine continuity breaks invalidate the old trail and abort an affected unsaved solve; normal packet-history waiting is not a break. Reset/resync snapshots never count as finishing moves. Only Separate and Inline remain; legacy Focus migrates to Inline. Separate wraps without widening the Timer root. Ready Sound prepares audio off-main. DEBUG diagnostics are implemented.
- **Phase 2A.1: complete; passed physical validation.** GAN Gen3/Gen4 history recovery scheduling and H-perm/M-slice recognition latency. Preserve normal timing/coalescing; no speculative protocol changes.
- **Phase 2B: complete; physically validated checkpoint.** Target-preserving Recovery-versus-Replan decision above the canonical feed, using a proven current-state anchor.

### Layering And Ownership

Earlier hardware notes recorded working protocol paths for GAN 16 UI, GAN 12 UI Maglev, GAN i4 Maglev, MoYu V10 AI, V11 AI and Super WeiLong V2 AI. This is protocol compatibility evidence, not permission to infer an exact consumer model from a generic advertisement. The 3D palette follows the existing csTimer reference; gyro-driven presentation and perfect M/E/S notation remain deferred.

BLE packet -> existing packet-loss/history recovery -> device normalization -> ordered canonical move/state with timestamp provenance -> scramble verification / solve lifecycle / later analysis.

Upper verification/Recovery must not know device-specific packet quirks. Trustworthy current facelets are distinct from trustworthy continuous history. Facelets remain the 3D rendering truth; do not reintroduce an animation queue that loses rapid publications. Keep diffuse/emission and existing palette behavior. TimerTabView currently orchestrates the session; avoid a parallel owner/state machine. Revisit a single owner only if Phase 2B requires correctness across view lifetimes.

### Phase 2A.1 Evidence And Implementation

User-supplied physical diagnostics: normal BLE-to-parser work is sub-millisecond, parser-to-main about 10-15 ms, protocol-to-canonical about 3-13 ms, and upper consumption/recognition effectively immediate. Normal device-clock solves showed stored == local first-to-last == device first-to-last, difference zero. An extreme H-perm showed approximately 3600 ms recognition latency with repeated history request/receive cycles; coalescing was disabled. Recovered history lacked device timestamps and used reconstructed/canonical-local fallback. These observations do not prove reconstructed absolute timing accuracy.

Local source inspection corrected the initial delay hypothesis: requests were already immediate. The 0.65 s hold only extends the optional coalescer's pending-move flush, and does nothing when coalescing is disabled. The old DEBUG `history.wait` label was misleading. Actual recovery liveness weaknesses were response-side draining with further requests disabled, head-adjacent-only history acceptance, and no idle lost-response retry.

Current change: Gen3/Gen4 share requested-range/deduplicated history backfill, modular ordered draining, immediate next-gap requests after a response, normalized-window throttling, and up to six requests per unresolved window with a single 0.3 s idle retry callback. This interval is a lost-response retry, never a pre-request hold. Progress reopens the budget. Reset/connection generation changes invalidate queued application/retry results. Existing buffer-loss continuity notification and timestamp provenance remain. No normal timing or slice behavior was changed.

Reference inspected: [current csTimer GAN source](https://github.com/cs0x7f/cstimer/blob/master/src/js/hardware/gancube.js), architecture only; no GPL implementation copied. It also requests live gaps immediately, uses idle state checking separately, and calls response-side eviction without requesting more history. CubeFlow deliberately makes response-side progress self-driving rather than copying that liveness dependency.

Limits: history responses carry only low-byte counters, no request/generation identifier or original device timestamps. Current-generation requested-range checks reject unsolicited, completed and out-of-window responses, but cannot prove the age of a delayed wire packet that exactly aliases a newly requested counter window. Half-range modular ordering assumes fewer than 128 unresolved counter steps. Bounded retry exhaustion preserves the unresolved gap; it does not invent continuity or a finishing move. The targeted multi-second recognition regression did not reproduce in the physical tests recorded below; this does not rule out all possible GAN history-recovery stalls.

Physical validation reported by the user at checkpoint closeout:

- Several normal device solves used `deviceClock`, with `stored_minus_move_s = 0` and stored == local first-to-last == device first-to-last.
- One H-perm solve and a stress solve containing roughly five H-perms completed without perceptible solved-recognition stalls. Rapid Recovery remained functionally correct.
- The heavier solve recorded `history.gap=104`, `history.gapRequest=48`, `history.request=52`, `history.received=45`, `history.backfill=42`, `history.retry=4`, and `canonical.publish=153`; `recognition_after_canonical_ms` was approximately -41 ms.
- Another H-perm-heavy solve had 35 gaps and 17 requests, with approximately +64 ms recognition-after-canonical. No `retryExhausted` was observed; `history.coalescingHold` remained `applied=false`. Observed timing provenance remained `deviceClock`, with matching stored/local/device intervals.
- Compared with the earlier approximately +3600 ms pathological case, the targeted regression did not reproduce under substantially heavier history-recovery stress. The negative estimate is not negative physical latency: canonical timestamps are clock estimates, not an independent physical reference. Retain the protocol/timestamp limitations above.

For future regressions, collect `[SCDEBUG] START`, `FINISH`, `DISPLAY`, `TIMING`, `PIPELINE`, `GAP`, and `STAGE` for a normal solve and a solve ending in H-perm with the same device/settings. New stages: `history.gap`, `gapRequest`, `retry`, `retryExhausted`, `received`, `backfill`, `drain`, and `coalescingHold` (requested versus actually applied). Compare recognition latency, stored-minus-move interval and timestamp source; canonical timestamp latency is not an independently measured physical-turn latency.

### Phase 2B Decision And Validation

Recovery remains the correctness foundation and immediate guidance for one- or two-move corrections. From three correction moves onward, Replan is the primary presentation path: retain the best executable Recovery internally as a safety fallback, but do not transiently publish its long move sequence while the verified target-preserving candidate is computed. First use the existing <=3 HTM optional shortcut, then compare the best correction HTM plus uncompleted current-plan tokens against the candidate; partial half turns retain one remaining action. A verified Replan wins whenever it is strictly shorter than the executable Recovery path; equal, longer, unavailable, invalid or otherwise rejected candidates restore the request's identity-bound Recovery fallback. The former six-move and 25% savings gates remain removed.

The original generated scramble permanently defines the authoritative target and remains the saved/exported scramble. Replan computes `inverse(current trustworthy state) * original target` and uses the existing bounded min2phaseCXX dependency to generate a direct current-to-target sequence of at most 21 HTM. Swift independently applies every returned move to the captured current facelets and requires the final state to equal the unchanged original target before adoption. Invalid states, unavailable/out-of-bound solutions and failed target verification fall back to Recovery. This is execution guidance toward the existing random-state target, not generation of a different target.

An adopted replan becomes the sole current execution plan; existing state-based commuting/partial/undo verification, Collapse/Trail presentation and guaranteed Recovery continue against it. At the correction-to-remaining-plan boundary, adjacent turns of the same face are normalized modulo four before cost comparison, verification, highlighting and Ready evaluation. Any original tokens absorbed by that normalization are marked as superseded in the executable plan, so presentation, workload and verifier progression all use the same route; for example, original `F` after an actual `F'` becomes only `F2`, never `F F2`. Cancellation can advance directly to the resulting verified checkpoint without changing the immutable target. A later deviation may replan again to the same original target. A candidate beginning with the inverse of the triggering move carries a one-move switching penalty, rejecting only a marginal immediate undo while allowing a clearly shorter path. Obsolete plans cannot return because adoption replaces the current progress model and increments its generation.

Planning is serialized off MainActor and stale queued work is cancellable. Adoption checks scramble epoch/version, exact source facelets, unchanged target, current replan generation, trusted continuity, deviation and idle preparation lifecycle. A new epoch is established on adoption without altering first/last move timing or GAN history/coalescing. If a genuine continuity break removes the reversible trail, the next authoritative snapshot can plan directly from that trustworthy state to the same immutable target; an equal-valued snapshot also restores canonical trust. Existing presentation snapshots retain the current plan and generation; no second session owner was introduced.

Timer-initiated connection readiness is separate from the low-level BLE `connected` state. The current connection attempt must still match, its reset-policy decision must be resolved, authoritative or locally confirmed facelets must exist, and canonical continuity/state must be trusted before move observation is presented as ready. Until then the Timer replaces Virtual Cube/guidance with Loading; readiness restores them and emits the shared Connected success HUD once for that attempt. Peripheral callbacks and delayed initialization requests are device/attempt guarded, and reconnect creates a new readiness transition. No pre-readiness turns are inferred.

Reset capability is protocol-owned rather than Timer-owned. GAN Gen2/Gen3/Gen4 use their established device-side reset command, remain untrusted until an authoritative facelet read-back arrives, and accept the actual device snapshot rather than assuming write success means solved. MoYu/MY32 has no established safe internal-state reset command, so reset uses a per-device software reference anchored to an authoritative raw snapshot. Reconnect without reset preserves the locally confirmed state only when the unchanged device snapshot matches that reference; a different snapshot discards the reference and restores device truth without inventing disconnected move history. Reset, failed history and explicit resync remain continuity boundaries.

Each Session is the authoritative owner of its selected event and Timing Method. Timer and Settings restore both through the same Core Data-backed configuration path when the selected Session changes or the app relaunches, and changes are written back only to that active Session. Existing Sessions without the optional Timing Method value migrate once from the legacy global preference, after which the persisted Session value wins; new Sessions default to 3x3 and Timer. Backups preserve both fields while remaining compatible with older backup payloads.

Automated verification: unsigned generic iOS Debug build, full CubeFlowTests including focused replan/pending-fallback and connection-readiness lifecycle coverage, localization checks and diff whitespace checks. DEBUG `[SCDEBUG] REPLAN` reports correction/current-plan remaining/total Recovery/candidate costs, inverse penalty, exact reason, generation transition and stale/lifecycle/continuity rejection with throttling; `[SCDEBUG] GUIDANCE` records unavailable, waiting, planning (including correction cost, trail length and triggering canonical move), Recovery fallback and restored states. Final physical validation passed: immediate one-/two-move Recovery, direct Replan at three or more corrections without a long-Recovery flash, fallback behavior, repeated/rapid replans, immutable-target completion, Timer Loading/reset-policy/one-shot Connected readiness, and restoration behavior. Phase 2A.1 physical evidence above remains separate.

### Remaining Smart Cube Sequence

1. **Phase 3-6 maintenance:** preserve accepted hardware/native state, Combined official timing, immutable scramble targets and raw reconstruction/Replay/TPS. Final visual gyro work remains a separate explicitly deferred feature.
2. **Phase 7 (design only):** deterministic state predicates and stable boundaries in an explicit method/frame; Cross/F2L/OLL/PLL, skips and versioned AUF handling. Method classification is heuristic, not raw truth; add Roux only with suitable evidence/fixtures.
3. **Phase 8 (design only):** trusted phase intervals/counts/TPS, observable pauses and trends. Equal/batched/fallback timestamps cannot prove recognition time. Keep Combined start/stop overhead separate and derived caches bounded/versioned/cancellable.
4. **Phase 9 (future):** algorithm recognition, execution/case statistics, efficiency and pause heatmaps with explicit inference confidence; no invented recognition-versus-execution ground truth.

Do not optimize the extreme long-deviation trail merely because cumulative work may approach O(N^2); preserve correctness and let Phase 2B address normal user workload first.

## P3 - Training And Data Depth

### Scramble And Training Controls

**Why it matters:** These improve deliberate practice, but they are less urgent than making competition-day and core timer flows dependable.

- Color-neutral and equal-probability scrambles.
- Configurable pre-scrambles.
- Training-aware completion for OLL, PLL, F2L, CMLL, and related subsets.
- qCube, qLast, and q2Look-style virtual cube views where they fit the native app.
- **Content foundation:** 45 bundled sets / 7,586 case entries; preserve established 3x3/2x2/big-cube/Megaminx/Pyraminx/Skewb coverage. Existing hidden training entrypoints are not a completed new training UX. See [content audit](docs/1.0-content-audit.md).
- **Square-1:** 967 MIT PBL recognition setups with explicitly labelled inverse-setup references added, not 967 curated speed algorithms. Native complete diagrams fix all 49 EP setups and other legal families; four existing baseline exceptions retain legacy assets. OBL/curated PBL redistribution, Karnotation conversion and unfamiliar 有特 EP/PBL taxonomy remain permission/definition-gated; these are not 2x2 categories.
- **FTO:** first-class practice generation/Timer/prefetch/diagram/palette/Data/statistics/backup workflow implemented; 16 generated edge-cycle references, not a complete Bencisco/Nautilus library. Pinned standalone MIT engine and independently validated state/net; device notation/color/cold-start acceptance remains. The [WCA announcement](https://www.worldcubeassociation.org/posts/changes-to-the-wca-s-list-of-official-events-june-2026) establishes introduction on 2027-01-02; verify official scrambling requirements rather than claiming this generator is certified TNoodle. Preserve Clock local practice/history through its announced official retirement.
- **Rights/model gates:** OBL/curated FTO datasets and legacy SpeedCubeDB redistribution need permission review; blind commutator training needs buffer/orbit/piece identities independent of personal lettering, Clock needs a pattern/state model. ZBLS's advertised count is not an implemented dataset.

### Advanced Statistics

- Configurable trimmed statistics and custom average lists.
- Metronome and focused training tools.
- Personal reconstruction/replay, move count, TPS, pauses, phase analysis/times, trends and method recognition belong in Data, including solve details where useful; engineering order follows the Smart Cube phases above.
- Later analysis must separate raw moves/timestamps from inferred human method labels. For ambiguous ZB/ZBLL, skipped steps or alternative methods, ask for user confirmation when useful and retain appropriate confirmed interpretations/preferences so similar cases do not repeatedly prompt. Do not present uncertain classification as fact or alter raw reconstruction truth.

### Backup Automation

- Optional automatic export and backup intervals.
- Clear success, failure, and last-backup states.

**Implemented manual interchange:** native optional input provenance/reconstruction bytes round-trip without guessing legacy sources; mixed-event csTimer exports split only exported sessions and retain distinct official event identity. csTimer cannot preserve all telemetry or generator variants; use native backup for lossless CubeFlow metadata. Automatic backup remains planned. See [event/provenance audit](docs/1.0-scramble-event-audit.md).

## Explore Foundation And Planned Participation

### Explore Home And Public Data

**Implemented foundation:** current Explore home composition, focused competitions, Rankings/Records/Recent Records, official profile navigation, filters and cache/error states. Preserve accepted typography/density and frozen Cubing Icons leading/grid alignment; no redesign in this pass. Future editorial/public stats/Weekly/Community depth remains distinct from the implemented foundation.

Explore is a content-first discovery layer, not merely a destination List, uniform Grid or identical-card dashboard. Maintain the established editorial rhythm; later content may add charts, Weekly and structured Community without turning the page into interchangeable promotional cards.

Use a stable skeleton with one contextual hero and very limited promotion of exceptional current content. Candidate hero priorities include a registered competition happening soon, Weekly ending soon, a significant WR, an upcoming competition or active Weekly. Do not randomly reorder the page or build AI/recommendation-feed infrastructure.

- **Competitions:** retain the focused existing destination described above.
- **Rankings & Records:** existing focused views and filters/navigation are implemented and preserved, including Recent Records. Official WCA records and provisional live records are distinct. Deeper historical progression/charts require actual source/coverage review, not relabelling a current record list as a complete history.
- **Public Stats:** discovery-oriented large-number facts can lead to full leaderboards/details. Candidates: most competitions, official solves, podiums, wins, countries, competitions by year, competition streaks, consecutive home-country competitions and longest competitive career. These are public WCA-derived stats, distinct from personal Data.

### WCA Profile Depth And Presentation

**Confirmed requirement:** Offer Cards and List presentations of the same WCA Profile information and actions. Share data loading and business logic, preserve navigation, and support localization, Dynamic Type, RTL and accessibility. Consider a native switch and saving the selection. Switch placement, card arrangement and transitions are open; conceptual mockups are not specifications.

**Expansion candidates:** Audit the existing public profile, competitions and results before adding anything. Consider a personal competition map, Championship Podiums, medals, historical WR/CR/NR, PB progression, and deeper event, career and geographic participation. Identify what already exists and extend it rather than duplicating current data or routes. Historical rankings, championship podiums and derived career statistics need verified source coverage first.

### Fellow Cubers And Competition Statistics

These are desired profile statistics, inspired by CubingChina. They measure shared attendance, not personal encounters or friendships. Define a consistent attendance rule from authoritative data before deriving counts.

- **Cubers Met:** Unique competitors who share at least one competition with the selected competitor. Explore NR/CR/WR rankings for this metric only if coverage and computation make them defensible.
- **Fellow Cubers / Most Shared Competitions:** Rank competitors by shared count; show name, region, first and most recent shared competition and date, with links to WCA Profile. Consider viewing all shared competitions with a selected competitor, plus search, sorting, filtering and pagination.
- **Seen Cubers:** Distribution of unique competitors who shared exactly one, two, three or more competitions.
- **Visited Provinces / Visited Regions:** Competition counts by normalized subdivision and by country or region.

**Exploratory additions:** New fellow competitors per competition; cumulative Cubers Met; fellow cubers by region; largest competition attended; most-visited city; competition calendar or heatmap; consecutive months with participation; event participation and official solve counts.

**Gate before implementation:** Audit data sources and architecture. Do not assume WCA API endpoints return these statistics. Assess cross-competition aggregation, identity deduplication, coverage of historical datasets, geographic normalization, caching and whether server-side precomputation is warranted. This is not backend work authorization.

### Weekly And Community

**Weekly (planned)** is CubeFlow-native participation/leaderboards under Explore, never mixed into the official WCA Competition list. It can launch the existing Timer with Weekly session/attempt/progress context, not become a permanent Timer layout mode. Use Apple-native capabilities where useful; backend-owned Weekly state remains separate from client execution.

**Community (long-term umbrella)** may include reconstructions, PB/solve posts, Weekly results, algorithm discussion, reactions/comments, following cubers and challenges/battles. Do not prematurely define it as Forums or make unrestricted media-heavy social networking a dependency.

Product progression, not an immediate delivery plan:
1. Public WCA-derived competitions, rankings, records and stats.
2. Weekly participation and leaderboards.
3. CubeFlow identity/profile, optionally linked to WCA identity.
4. Online battles/matchmaking and richer shared activities.
5. Decide whether/how much discussion/forum functionality is actually useful.

### Official Results And Reconstruction

**Invariant:** an official WCA result reconstruction is not Smart Cube telemetry recorded during that official solve. Do not imply an electronic cube captured official competition moves.

One Reconstruction concept supports manual entry, video/memory analysis, recreating the official scramble later with Smart Cube input, and import. Optional provenance (Manual, Smart Cube Assisted, Imported) describes input method, not authenticity. Do not invent trust categories that imply assisted recreation proves the original moves.

- **WCA-linked/verified official result:** competition/event/round/attempt/time and official identity.
- **Complete/valid reconstruction:** supplied moves mathematically solve the official scramble state. This does not prove those were the actual competition moves.
- Desired linkage: Competition <-> Official Result/Round/Attempt <-> optional Reconstruction <-> WCA/CubeFlow profile <-> optional Community share.
- Later recreation attaches to this workflow; it must not create a fake normal solve in personal Data.

## Planned Sessions, Rulesets And Multiplayer

### Current Local Behavior Must Remain Available

**Implemented:** Head-to-Head and Side-by-Side are local two-person Timer experiences with continuous cumulative wins. A solve pair has its own ready/start/finish lifecycle, but there is no fixed match length, set format, or automatic match ending. Players independently choose touch, manual entry, a Smart Cube or a supported Bluetooth timer; the event and scramble are shared. Each finisher can prepare one round ahead, but neither can start that round until both complete the current one. Handicap remains per player. Side-by-Side means same-device landscape split-screen, not networking. See the [shared-round closeout](docs/wca-recovery-battle-nov16.md).

"Free Play" is a useful future name for these semantics, not an instruction to rename current UI. Preserve this simple default when optionally adding richer rules.

**Future Battle history:** Preserve the existing local flow while exploring an explicit match history and the opt-in save/share boundaries below. This is not automatic persistence of an opponent's results.

### Orthogonal Dimensions

| Dimension | Examples; none implicitly determines another dimension |
| --- | --- |
| Activity/session context | Solo practice, local two-person play, group practice/competition, Weekly, online battle |
| Ruleset | Free Play, fixed solves (including 5/12), Ao5/Ao12 aggregation, solve wins, sets, first-to-N solves/sets, turn order, same/independent scramble, inspection, penalties and tiebreaks |
| Timing/input | Touch, keyboard where appropriate, Bluetooth Timer, Smart Cube, future devices |
| Transport/discovery | Same device, LAN, internet/server/WebSocket, proximity-assisted pairing, QR, session code, account invite |

Advanced rules are not inherently online. Reuse logical rulesets across local and online contexts; transport changes, competition semantics should not. Future formats may include Free Play, Fixed Solves, Sets and Custom. Data-driven head-to-head rules can specify points/solves per set, sets per match, starting competitor/alternation, event, inspection, +2/DNF and tiebreaks. External leagues can inspire formats, but must not define a hard-coded engine.

Keep the Timer's upper-left native Menu focused on experience/layout (conceptually Solo, Head-to-Head, Side-by-Side). Do not cram a rules engine/toggles into it. Richer rules belong in a separate contextual Format surface after entry; exact sheet/popover/navigation design is open. Nearby is pairing/session discovery, not a peer layout concept. A contextual "Play Together..." shortcut may complement Explore's full discovery entry.

### Groups, Authority And Ownership

- Groups support casual Practice Together and Competition, not only 5/12-solve formats. Twenty participants need only their twenty phones; two-person battles need only the participants' devices.
- A dedicated spare Host is never mandatory. The creator/organizer may compete. Separate logical authority from hardware; optional authority transfer remains a design question.
- Optional Organizer Console/Host, Public Display or later Judge roles can exist. Mac/Windows consoles could manage participants, readiness, scrambles, attempts, penalties, results, leaderboard and session state without becoming a participation requirement.
- In same-device play, do not silently save the other person's solves into the owner's Data. Planned closeout lets the owner select a save destination and share/export the other participant's solves.
- Real user-owned local/group/Weekly/online solves may enter Data with activity context; official reconstruction replays are not real new solves.
- Define stable platform-neutral solve/session interchange; Share Sheet/AirDrop are Apple transports, not the data format. Recipients should open shared data in CubeFlow and choose an existing/new session or appropriate destination. Exact schema/file extension is open.

### Pairing And Session Protocol

**Exploratory Apple UX:** both users enter a join/battle flow, bring supported iPhones close, disambiguate the intended participant, confirm and join. Do not assume private NameDrop APIs. Nearby Interaction/UWB helps ranging/pairing, not session data transport. Use runtime capability checks; do not raise the whole deployment target for an optional enhancement. Unsupported devices retain local discovery, QR/code, invite or internet fallback.

**Architectural direction:** serializable platform-neutral SolveResult, Session, Participant, Round, Attempt, Scramble, Penalty, Ruleset and MatchState concepts. The schema and serialization technology remain open. Do not expose Swift-only wire types or depend on deprecated Apple-only peer APIs. Native discovery/networking adapters can differ by platform while sharing logical session semantics; LAN and internet/WebSocket are transports, proximity only assists discovery.

## Platform, Sync And Infrastructure Direction

### Apple First, Not Apple Complete

Develop iPhone/iPad/Mac together where practical. Stabilize/mature/release the core product and session/data semantics before the first major expansion, likely Android; do not wait for every long-term Apple idea. Windows follows with strong organizer/large-screen potential, then HarmonyOS as demand warrants, Linux much later. This is strategy, not an immutable release promise or instruction to start another client now.

Use platform strengths rather than force parity: iPhone portability/touch/camera/proximity, iPad Side-by-Side, Mac/Windows organizer/data/keyboard, and native Android/HarmonyOS integrations.

### Responsibility Boundaries

CubeFlow remains local-first: ordinary timing/scrambles, private solve/session operations, local analytics/training and device integration must not become server-dependent.

| Owner | Responsibility |
| --- | --- |
| CloudKit (planned) | Private Apple-device sync for appropriate personal solves/settings/data; plan conflict resolution, offline changes, retry/reliability and multi-device lifecycle, not just a sync checkbox |
| CubeFlow backend/ECS (planned public services) | Accounts/public identity, Weekly, Community/reconstruction metadata, coordination/matchmaking, leaderboards, APIs, lightweight real-time messages and selected public-data cache |
| WCA/public sources | Authoritative official competitions/results/rankings/records/public data |
| Object storage/CDN | Avatars, images and later video; not ECS system disk |
| App Store/GitHub/platform releases | Application/source distribution; not large IPA/APK downloads from the small ECS |

Deployment remains gated on explicit confirmation of ICP completion and authorization. Private CloudKit sync is not the public Community/battle backend. A small ECS can initially support a lightweight/static website, API, small database, Weekly/metadata and low-traffic session coordination; ready/start/time/penalty/result messages are small. Scale from measured CPU/RAM, DB latency/connections, API latency, concurrent sockets and bandwidth, not the word "Community".

Keep the product website lightweight/static where practical, optionally linking public services/share pages later; do not turn the whole product into a web app or lock this roadmap to an unconfirmed framework. This is a distribution boundary, not website implementation work.

### Media And Rolling Capture

Early Community should favor reconstructions, text, stats, WCA links, reactions/comments and small avatars. Images later; video later still with deliberate duration, compression/resolution, retention, cleanup, storage and egress limits. No unlimited video assumption; use object storage/CDN.

**Exploratory, long-term:** optional PS5-like rolling camera buffer, allowing the user to save preceding seconds/minutes after a PB or manually, with configurable duration and eventual Solve/Community linkage. Future design must cover permission, visible capture state/privacy, memory/storage, compression, energy/thermals, lifecycle/background limits and cleanup. Never compromise Timer latency or timing correctness. Do not implement now.

## Non-goals

- Do not copy web-only csTimer settings such as ads, floating browser windows, or desktop keyboard layout controls.
- Do not depend on private CubeStation protocols or undocumented account/server behavior.
- Do not scrape Competition Groups when the authoritative WCIF assignment data is available directly from WCA.
