#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
products=.build/Preview/Build/Products/Debug
xcodebuild -project LiquidOMaker.xcodeproj -scheme LiquidOMaker -destination 'platform=macOS' \
    -derivedDataPath .build/Preview -configuration Debug build
swiftc -swift-version 6 -I "$products" "$products/LiquidOSurface.o" \
    LiquidOMaker/{Studio,FillWheel,PhonePreview}.swift Tests/StudioChecks.swift -o .build/Preview/StudioChecks
.build/Preview/StudioChecks
