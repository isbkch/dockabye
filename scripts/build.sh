#!/bin/bash
# scripts/build.sh [Debug|Release]  ->  build/Dockabye.app (Release) or build/dd/Build/Products/Debug
set -euo pipefail
cd "$(dirname "$0")/.."
CONF="${1:-Release}"
[ -d Dockabye.xcodeproj ] || xcodegen -q
xcodebuild build -project Dockabye.xcodeproj -scheme Dockabye -configuration "$CONF" -destination 'platform=macOS,arch=arm64' -derivedDataPath build/dd -quiet
if [ "$CONF" = Release ]; then rm -rf build/Dockabye.app; ditto "build/dd/Build/Products/Release/Dockabye.app" build/Dockabye.app; echo "build/Dockabye.app"; fi
