#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/SnapToClipModules"
options=(-swift-version 6 -target "$(uname -m)-apple-macosx13.0")
xcrun swiftc "${options[@]}" Sources/Capture.swift Tests/CaptureTests.swift -o build/CaptureTests
build/CaptureTests
xcrun swiftc "${options[@]}" Sources/{Markup,Preview,Editor}.swift Tests/MarkupTests.swift -o build/MarkupTests
build/MarkupTests
