# CubeFlow

CubeFlow is a speedcubing companion app built with SwiftUI and Core Data.
It combines a competition-style timer, training resources, analytics, and WCA-connected tools in one iOS app.

## License and Third-Party Materials

Copyright (C) 2026 Paul Sun

CubeFlow's first-party source code and documentation in this and future versions
are licensed under **GPL-3.0-only**. See [LICENSE](LICENSE) for the complete GNU
General Public License version 3 and [NOTICE.md](NOTICE.md) for scope and notices.
This is version 3 only, not a grant to use later GPL versions.

Third-party code, fonts, images, data, and other materials retain their respective
licenses; the root license does not relicense them or resolve unknown permissions.
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Previously distributed
MIT-licensed versions retain their existing grants; the original notice is
preserved in [LICENSES/CubeFlow-MIT-historical.txt](LICENSES/CubeFlow-MIT-historical.txt).

The app uses the unmodified Rust TNoodle port for scramble generation. See the
[Rust build instructions](docs/rust-scramble-engine.md) and
[third-party source and notices](THIRD_PARTY_NOTICES.md). The older Java/Graal
inventory remains [historical](docs/TNOODLE-SOURCE.md). Neither engine
migration clears unrelated distribution gates; see the
[licensing release gate](docs/licensing-release-gate.md).

## What CubeFlow Does

CubeFlow helps cubers practice, track improvement, and stay connected to official competition data.
The app is organized into five primary tabs:

- Timer
- Data
- Algs
- Explore
- Settings

Competitions is a dedicated destination within Explore.

## Core Features

### 1) Timer and Solve Capture

- Full-screen solving flow designed for speedcubing sessions.
- Native Rust scramble generation for standard events and FTO, with the separate Swift Fast 4x4 practice variant.
- Support for WCA inspection configuration.
- Configurable timer behavior and update precision.
- Optional typed/manual time entry in addition to timer input.
- Result handling for solve outcomes (e.g. normal result, penalties, DNF flows).

### 2) Sessions and Solve History

- Create and manage multiple solving sessions.
- Save solves with timestamps, scramble data, and result metadata.
- Switch active session context and keep training data separated by purpose.
- Persist local sessions and solves using Core Data (`Session`, `Solve`).

### 3) Performance Analytics (Data Tab)

- Solve history browsing with session-aware filtering.
- Running metrics such as current averages and records.
- Aggregated statistics views for tracking progress over time.
- Background metric recalculation patterns to keep UI responsive.

### 4) Algorithms Library and Training

- Dedicated algorithms section for categorized method content.
- Bundled algorithm resources and related visual assets.
- Designed to support quick lookup and focused study inside the app.

### 5) Competitions and WCA-Oriented Tools

- Competition discovery and browsing workflows.
- WCA account sign-in experience from settings.
- Profile-driven features and results retrieval integrations.
- Competition presentation options tailored to quick browsing.

### 6) Personalization and UI Customization

- System Default language selection and explicit in-app language overrides.
- Timer typography controls:
  - Font size
  - Font design
  - Font weight
- Scramble and average text appearance customization.
- Background image and appearance styling options.
- Alternate app icon support.

### 7) Device and Integration Features

- Bluetooth integration for compatible smart timers and Smart Cubes.
- Native bridge components for scramble/solver integrations.
- Import/export foundations for backup and data transfer workflows.

## Technical Highlights

- SwiftUI app architecture with platform-aware entry points.
- Core Data persistence container configured for local storage.
- C bridge for Rust scramble generation and Objective-C++ interop for Smart Cube Guidance.
- Extensive bundled resources for algorithms, icons, and imagery.
- Settings-driven behavior controlled through `@AppStorage`.

## Current Scope

The iPhone experience is the primary active product surface.
The project structure includes placeholders for iPad and macOS entry views as the app evolves.

## Why CubeFlow

CubeFlow aims to be an all-in-one tool for cubers:

- Time solves quickly.
- Analyze progress deeply.
- Study algorithms efficiently.
- Connect practice with real competition context.

