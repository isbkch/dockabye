#!/bin/bash
# Builds and runs the unit tests (core logic only; never touches running apps).
set -euo pipefail
cd "$(dirname "$0")/.."
[ -d Dockabye.xcodeproj ] || xcodegen -q
xcodebuild test -project Dockabye.xcodeproj -scheme Dockabye -destination 'platform=macOS,arch=arm64' -derivedDataPath build/dd "$@"
