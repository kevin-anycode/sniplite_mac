#!/bin/sh
set -e
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "xcodegen is required. Install it with: brew install xcodegen"
    exit 1
fi

xcodegen generate
xcodebuild -project Sniplite.xcodeproj -scheme Sniplite -configuration Release \
    -derivedDataPath build -destination 'generic/platform=macOS' \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build

APP="build/Build/Products/Release/Sniplite.app"
echo "Built $APP"
if [ "$1" != "--no-open" ]; then
    open "$APP"
fi
