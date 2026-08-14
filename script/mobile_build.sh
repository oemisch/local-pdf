#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

"$project_root/script/generate_mobile_project.sh"

exec xcodebuild \
    -project "$project_root/Mobile/LocalPDFMobile.xcodeproj" \
    -scheme LocalPDFMobile \
    -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$project_root/.build/mobile-derived-data" \
    CODE_SIGNING_ALLOWED=NO \
    build
