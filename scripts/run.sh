#!/bin/bash
# Build, ad-hoc sign with entitlements, then run displayDog.
# FirebaseAuth needs keychain access, which an unsigned `swift run` binary lacks.
set -euo pipefail

cd "$(dirname "$0")/.."

swift build

BIN=".build/arm64-apple-macosx/debug/displayDog"
if [[ "$(uname -m)" != "arm64" ]]; then
    BIN=".build/x86_64-apple-macosx/debug/displayDog"
fi

codesign --force --sign - \
    --entitlements displayDog.entitlements \
    "$BIN"

exec "$BIN"
