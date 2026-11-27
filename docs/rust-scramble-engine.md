# Rust Scramble Engine

## Build

CubeFlow links the original crates.io `tnoodle-rs =0.1.1` through
`RustScrambler/Cargo.toml` and its checked-in Cargo.lock. CubeFlow's Rust
package declares Rust 1.94 or later (tested with 1.100.0). Install Rust and Cargo
using [rustup](https://rustup.rs/) if they are not already available. In the
developer shell, install the iOS targets for the architectures you build:

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
# Only for an Intel or universal simulator build:
rustup target add x86_64-apple-ios
```

Xcode locates Cargo through PATH and `$HOME/.cargo/bin`. Both Debug and
Release build the library with `cargo build --locked --release`. The script
uses Xcode's SDKROOT, ARCHS and IPHONEOS_DEPLOYMENT_TARGET (15.0), and combines
slices only for a multi-architecture build. Output and Cargo's incremental
cache are under the Xcode target intermediates. The phase checks on each
Xcode build so target changes cannot silently reuse the wrong library; Cargo
does not recompile fresh inputs, and the phase leaves an identical archive's
timestamp alone. Package fetching happens through Cargo on the first build.
The iOS-only Timer engine is not linked into the existing macOS/visionOS shells.
Use a clean build output for the first build after switching from a checkout
with the old runtime. The previous packaging script wrote the framework
without registering it as an Xcode output, so a previously built app bundle
is not suitable evidence that the framework is absent.

Standalone verification:

```sh
cargo test --manifest-path RustScrambler/Cargo.toml --locked --release
xcodebuild -project CubeFlow.xcodeproj -scheme CubeFlow -configuration Debug \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## Ownership and Behavior

The C ABI takes a fixed unsigned event ID and returns a caller-owned UTF-8
string or null. Swift copies and frees each successful allocation exactly
once. An unwinding Rust panic, invalid ID, empty output or bad C-string
conversion returns null. A process abort (such as OOM) cannot be recovered
at this boundary. Callers do not share result buffers.

Timer's generation and delivery queues, request identity, scramble-to-solve
assignment and per-member MBLD batching remain the same. FTO retains its
four-entry reserve and two producer queues. Rust's upstream immutable
lookup tables are global; FTO and 4x4 search scratch belongs to the calling
thread and drops when that thread exits. A stale Swift completion is still
rejected; unmodified upstream generation is synchronous and is not
cooperatively cancellable mid-search.

Standard 3x3, OH, FMC and 3x3 BLD (including each MBLD member) use the upstream
200 ms search setting via `with_min_search_time`, not a sleep. That is a search
policy, not a guarantee that every seed takes exactly 200 ms. FMC is generated
with upstream boundary constraints and `R' U' F` padding; Swift does not
re-pad it. The independent C++ Min2Phase solver and bridge used by Guidance
are unchanged.

Swift Fast 4x4 remains a separate 40-turn unofficial practice variant. It
samples all six outer and wide turns and forbids consecutive same-axis turns.
Upstream `four_by_four_random_turns()` also targets 40 turns, but uses canonical
move merging and may retain independent same-axis turns. The Swift rule
provides more axis changes and preserves existing practice notation. Both
mix centers, edges, and corners; neither is a uniform random-state generator.
Official-style 4x4 and 4x4 BLD still use upstream three-phase random-state
generation, not the fast practice path.

New Clock output has 9 dial turns, `y2` and 5 dial turns, without terminal
pins. The independent historical diagram parser still applies terminal pin
tokens as positions and does not rewrite stored notation. FTO's old color and
sticker mapping is retained in a deterministic JS replay module with no
solver or random number generator.

## Provenance and Distribution

See [Third-Party Notices](../THIRD_PARTY_NOTICES.md) for the exact Rust
revision, package checksum, licenses and corresponding-source instructions.
The native Java/Graal source inventory is archival evidence for older builds.
No WCA certification or bit-for-bit equivalence with the previous native
binary is claimed. The code uses OS entropy and SHA-1 for upstream scramble
PRNG, not encryption of user data.

To prepare and verify a local dependency source snapshot from the repository
root, including all versions in the lockfile:

```sh
out="$PWD/build/rust-release-source"
mkdir -p "$out"
cargo vendor --manifest-path RustScrambler/Cargo.toml --locked \
  --versioned-dirs "$out/vendor" > "$out/vendor.toml"
SDKROOT="$(xcrun --sdk iphoneos --show-sdk-path)" \
IPHONEOS_DEPLOYMENT_TARGET=15.0 CARGO_TARGET_DIR="$out/target" \
cargo --config "$out/vendor.toml" build --manifest-path RustScrambler/Cargo.toml \
  --locked --offline --release --target aarch64-apple-ios
```

For source delivery, include the original bundled notices and use a
portable relative vendor location in the delivered Cargo configuration.
Source delivery is for a specific app build and is separate from whether
its store distribution terms and installation requirements are compatible.
