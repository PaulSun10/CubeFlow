#!/bin/sh
set -eu

# Additional platform shells do not compile the iOS Timer generation pipeline.
case "${PLATFORM_NAME:?Set by Xcode}" in
    iphoneos|iphonesimulator) ;;
    *) exit 0 ;;
esac

export PATH="$HOME/.cargo/bin:$PATH"
if ! command -v cargo >/dev/null || ! command -v rustc >/dev/null; then
    echo "error: CubeFlow requires Rust and Cargo. See docs/rust-scramble-engine.md for setup." >&2
    exit 1
fi

: "${PROJECT_DIR:?}" "${TARGET_TEMP_DIR:?}" "${ARCHS:?}" "${SDKROOT:?}"
export IPHONEOS_DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:?}"
export CARGO_TARGET_DIR="$TARGET_TEMP_DIR/RustScrambler-$IPHONEOS_DEPLOYMENT_TARGET"
output="$TARGET_TEMP_DIR/libcubeflow_scrambler.a"

# Xcode uses CURRENT_ARCH=undefined for scripts. Build the effective ARCHS
# instead, including both slices for a universal simulator configuration.
build_slice() {
    case "$PLATFORM_NAME:$1" in
        iphoneos:arm64) target=aarch64-apple-ios ;;
        iphonesimulator:arm64) target=aarch64-apple-ios-sim ;;
        iphonesimulator:x86_64) target=x86_64-apple-ios ;;
        *) echo "error: Unsupported Rust scramble target: $PLATFORM_NAME/$1" >&2; exit 1 ;;
    esac
    libdir="$(rustc --print target-libdir --target "$target")"
    if ! find "$libdir" -maxdepth 1 -name 'libstd-*.rlib' -print 2>/dev/null | grep -q .; then
        echo "error: Missing Rust target $target. Run rustup target add $target." >&2
        exit 1
    fi
    cargo build --manifest-path "$PROJECT_DIR/RustScrambler/Cargo.toml" \
        --locked --release --target "$target" >&2
    printf '%s\n' "$CARGO_TARGET_DIR/$target/release/libcubeflow_scrambler.a"
}

architectures=$ARCHS
set --
for arch in $architectures; do
    slice=$(build_slice "$arch")
    set -- "$@" "$slice"
done
temp="$output.tmp.$$"
trap 'rm -f "$temp"' EXIT HUP INT TERM
if [ "$#" -eq 1 ]; then
    cp "$1" "$temp"
else
    xcrun lipo -create "$@" -output "$temp"
fi
# Keep the link input timestamp stable when Cargo reused the archive.
if ! cmp -s "$temp" "$output"; then
    mv "$temp" "$output"
fi
