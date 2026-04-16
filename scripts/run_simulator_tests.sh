#!/usr/bin/env bash
set -euo pipefail

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17}"
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination "$DESTINATION"
