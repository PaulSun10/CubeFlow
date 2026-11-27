# CubeFlow Engineering Guide

## Scope and Working Agreement

- CubeFlow is a native, local-first speedcubing app. Timing, scrambles, private solve and session data, local analysis and training, and local device integration must not depend on a server.
- This repository owns the app, not CubeFlow Web, the OAuth Broker, or production infrastructure. For cross-system work, give the owner a contract or handoff to route to the appropriate team. Do not make the other team's changes here.
- Distinguish read-only investigation, design proposals, authorized implementation, and release authorization. A roadmap entry, completed implementation, or successful build authorizes none of the next steps on its own.
- Before substantial work, inspect Git status, the current implementation, and the latest relevant decisions. Resume from the actual worktree and saved evidence; don't restart completed work or treat a historical report as current state.
- Extend the existing architecture and find the authoritative state owner before changing stateful behavior. Keep changes scoped; avoid parallel implementations, speculative abstractions, new dependencies, broad rewrites, and unrelated cleanup.

## Repository Map and Records

| Location | Responsibility |
| --- | --- |
| `AGENTS.md` | Durable engineering rules and working conventions. |
| [ROADMAP.md](ROADMAP.md) | Product direction, implementation and acceptance status, priorities, and deferred work. Not an implementation queue. |
| [README.md](README.md) | Project overview, setup, build, and usage. Check dated descriptions against the source. |
| [docs/](docs/) | Technical decisions, investigations, implementation and verification reports, and acceptance records. Read the relevant closeout before changing accepted behavior. |
| Ignored `build/` | Local logs, benchmarks, screenshots, DerivedData, and result bundles. Preserve useful evidence; don't make ordinary builds or tests depend on untracked local captures. |

The SwiftUI app uses Core Data via [PersistenceController](CubeFlow/Models/PersistenceController.swift), not SwiftData. iPhone is the primary product surface: Timer, Data, Algs, Explore (including Competitions), and Settings. Preserve the distinct iPad and Mac entry points, existing visionOS build configuration, and current deployment targets. Check the [Xcode project](CubeFlow.xcodeproj/project.pbxproj) rather than assuming feature parity or equating an SDK version with the minimum OS.

The iOS Timer uses a pinned Rust TNoodle port via a C ABI and Xcode build phase, with a separate Swift Fast 4x4 practice path. Smart Cube Guidance retains its C++ Min2Phase bridge. The generator, notation/state interpretation, diagrams, and Guidance are separate concerns. Preserve historical interpretation and required rendering fallbacks; a resource is not unused just because it no longer generates scrambles. See [Rust engine build and ownership](docs/rust-scramble-engine.md) and [native diagram decisions](docs/native-scramble-diagram-rendering.md), checking dated coverage tables against today's code.

## Native UI and Accessibility

- Prefer public Apple frameworks and native SwiftUI/UIKit controls where they fit. Use app-specific components when cube notation, diagrams, timing, or hardware interaction genuinely require them.
- Use genuine Liquid Glass where appropriate on supported systems, with established older-OS fallbacks. Do not glass-style every surface or claim a custom blur, opacity change, or material effect is native Glass.
- Preserve accepted layout, native feedback, navigation, toolbar ownership, safe areas, scroll behavior, gesture handling, and animation semantics. Reuse established controls before adding another implementation. Redesign accepted UI only when explicitly required.
- Keep input feedback immediate. Fix the owning layout, state, or compositing problem; do not conceal it with artificial delays, animation masks, forced scroll offsets, or gesture blocking.
- Respect Dynamic Type, VoiceOver, localization, RTL, Light/Dark appearance, Reduce Motion, and relevant accessibility settings. Follow the existing localization and fallback conventions; verify affected resources.
- Owner-confirmed physical-device feedback is authoritative for interaction and visual acceptance. Simulator observations may help explain behavior but do not overrule it.

## Correctness and Data Ownership

- **Timer:** Measure elapsed time independently of the display refresh cadence. Preserve scramble request/assignment identity through preparation, text and diagram publication, timing, solve capture, and persistence. Publish matching text and diagrams, not a mixed pair or a blank intermediate card.
- **Asynchronous work:** Scope work to the current session, event, device, attempt, or round as appropriate. Validate identity and freshness at publication; cancellation alone is not proof that a stale callback cannot arrive.
- **Data:** Preserve session-specific settings, historical solves and notation, backup compatibility, and provenance. Do not silently modify, delete, reinterpret, or migrate existing user data. Distinguish official results, provisional live results, practice solves, and reconstructed data.
- **Smart Cube:** Canonical device state and move history are authoritative; rendering is a presentation consumer. Never drop authoritative physical moves for frame rate. Guidance must validate device, source state, target, and request generation before adopting a result; do not claim global optimality without proof.
- **Battle:** Keep participant ownership, per-device input, round and scramble identity, readiness barriers, and scoring semantics intact. Reject stale starts, finishes, or submissions; do not turn Battle output into Solo solve history implicitly.

Refer to [pipeline ownership and verification](docs/post-rust-scramble-pipeline-optimization.md) and the [Battle and WCA closeout](docs/wca-recovery-battle-nov16.md) for detailed examples. Verify current code before relying on any dated status in those reports.

## Performance and Investigation

- Attribute the bottleneck before optimizing: distinguish computation, queueing, publication, visible frames, and resource lifetime. Compare equivalent output and workloads with a matched baseline and record hardware/OS, configuration, and what was measured.
- Separate microbenchmarks, simulator probes, mounted application tests, and physical-device measurements. Do not extrapolate isolated timing into app-wide latency, FPS, RAM, battery, or energy claims.
- Preserve data integrity, guidance freshness, responsiveness, and native interactions. Avoid artificial startup delays, unnecessary eager initialization, long-lived background work, and unbounded caches. Don't trade startup time for a first-use stall without measuring both.
- Remove task-local experiments if their measured trade-offs do not justify retention and the removal is in scope. Document material rejected approaches and why. Do not reopen accepted performance work without new evidence or an explicit requirement.

## Testing and Verification

- Pick checks based on behavior and risk. Use focused regression tests for small changes and broader suites when warranted. `CubeFlowTests` has XCTest and Swift Testing; `CubeFlowUITests` is the mounted UI target. Use isolated in-memory or temporary stores, deterministic fixtures, and mocked services. Never use the owner's solve database, credentials, or live account sessions as test fixtures.
- For simulator testing, use [the bounded runner](Scripts/run-xcode-tests.py) with one explicit simulator destination, `-only-testing:`, and a fresh log under `build/`. See [runner arguments and verification conventions](docs/test-infrastructure-stabilization.md). Reuse unchanged test products when practical; inspect saved logs and result bundles after interruptions before rerunning only the missing checks.
- Use the [Rust engine guide](docs/rust-scramble-engine.md) for toolchain setup, pinned build inputs, and focused Rust checks. The Xcode phase uses a locked Release Rust build for both app configurations. Don't fetch or install missing tooling or dependencies without approval.
- Investigate failures. Do not hide them by removing coverage, loosening assertions, extending arbitrary timeouts, or adding unjustified skips. Report actual pass, fail, skip, timeout, and not-run outcomes separately, including pre-existing issues when known.
- Preserve meaningful evidence and avoid redundant artifacts. Before any authorized cleanup, identify task-owned outputs, ensure they are not in use or needed as evidence, and leave shared caches, installed simulators, user files, and ambiguous material alone.
- A build proves compilation and linkage for its configuration, not runtime compatibility. A simulator does not establish physical BLE behavior, Glass appearance or animation quality, hardware latency, or energy use. Mark physical acceptance only after explicit owner confirmation.

For an unsigned app compile check, when warranted:

```sh
xcodebuild -project CubeFlow.xcodeproj -scheme CubeFlow -configuration Debug \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Run `git diff --check` for edits; check new files as well. Do not run app builds or tests for documentation-only work unless necessary to verify the requested change.

## Authorization and Worktree Safety

- Preserve the dirty worktree and unrelated user changes. Inspect the intended diff and do not overwrite or revert work outside scope. Read-only Git inspection is fine; ask before proceeding if unexpected concurrent changes make the scope uncertain.
- Do not stage, commit, push, tag, reset, clean, rebase, amend, rewrite history, or change branches without explicit authorization. Release authorization is separate from Git authorization.
- Do not operate physical devices, install software, download new dependencies or external assets, change signing/provisioning, or archive, upload, or distribute without explicit authorization. Do not remove historical code, resources, docs, or evidence unless removal is established as in scope.
- Do not perform production OAuth, access production credentials, or change production service configuration without explicit authorization. Keep development and test fixtures off live sessions by default.

## Security, Privacy, Licensing, and Distribution

- Preserve app/Broker ownership: the Broker handles the confidential OAuth exchange; the app stores its session in Keychain and uses the authorized WCA transport for WCA data. Do not embed provider secrets, broaden credential destinations, or bypass callback validation, session isolation, or logout protection.
- Never expose credentials, tokens, private keys, or sensitive diagnostic contents in logs or reports. Keep diagnostic data minimal and scoped. Respect the difference between local personal data and public records; don't transmit private solves, drafts, or other data implicitly.
- Keep DEBUG diagnostics, mock transports, fixtures, and development playgrounds out of Release. Check the actual Release configuration and applicable artifact; do not remove a production path simply because it shares a component with a debug tool.
- Keep [privacy declarations](CubeFlow/PrivacyInfo.xcprivacy), [permission descriptions](Config/Info.plist), and policy/Store answers consistent with the actual app and retained server data. Do not make up required reasons or infer no collection from local code alone.
- First-party code is GPL-3.0-only. Follow [NOTICE.md](NOTICE.md) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Preserve original licenses, copyright, attribution, and source provenance; verify redistribution rights for bundled data, fonts, images, and code rather than assuming the first-party grant covers them.
- Plan build-specific GPL Corresponding Source delivery, including required dependencies, FFI, build controls, and notices. Source must match the distributed binary; local availability or a general repository link is not clearance. Keep legacy distribution obligations separate from current build inputs. See [the release gate record](docs/licensing-release-gate.md) for context, not a current clearance decision.
- Get explicit owner authorization for publication or distribution. For a release, verify the candidate's version, platform, signing, packaging, privacy and export evidence and matching source delivery. Do not assert legal or distribution clearance without the applicable evidence and owner/legal confirmation.

## Documentation and Closeout

- Proactively decide whether durable documentation is warranted. Substantial features, architecture or migrations, performance and complex bug investigations, multi-stage UI work, security/licensing changes, and release validation normally warrant an update under `docs/` within the authorized scope. Straightforward fixes do not need standalone reports.
- Prefer an existing relevant report or consolidated closeout. Record scope and baseline, confirmed causes, chosen design and ownership, important rejected alternatives and evidence, what changed or was preserved, actual checks and raw evidence paths, physical acceptance, and remaining limits. Label superseded findings without erasing historical evidence.
- Maintain `ROADMAP.md` when meaningful implementation status, confirmed acceptance, product decisions, or deferred work changes, when the task permits it. Do not put temporary priorities, versions, benchmarks, or machine-local paths in this guide.
- Close out with what changed and why, actual verification, what remains unverified, and genuine blockers or owner decisions. Distinguish proposed, implemented, automatically verified, and physically accepted work. Never manufacture results or call incomplete work complete. Stop at the authorized scope.
