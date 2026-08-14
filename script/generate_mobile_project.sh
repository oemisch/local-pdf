#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
required_xcodegen_version=2.45.4

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "XcodeGen is required. Install it with: brew install xcodegen" >&2
    exit 127
fi

actual_xcodegen_version=$(xcodegen --version | awk '{ print $2 }')
if [ "$actual_xcodegen_version" != "$required_xcodegen_version" ]; then
    echo "XcodeGen $required_xcodegen_version is required (found $actual_xcodegen_version)." >&2
    exit 78
fi

LOCAL_PDF_IOS_BUNDLE_ID=${LOCAL_PDF_IOS_BUNDLE_ID:-com.alexander.localpdf.ios}
LOCAL_PDF_IOS_ACTION_BUNDLE_ID=${LOCAL_PDF_IOS_ACTION_BUNDLE_ID:-${LOCAL_PDF_IOS_BUNDLE_ID}.action}
export LOCAL_PDF_IOS_BUNDLE_ID LOCAL_PDF_IOS_ACTION_BUNDLE_ID

exec xcodegen generate \
    --spec "$project_root/Mobile/project.yml" \
    --project "$project_root/Mobile"
