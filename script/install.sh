#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE_APP="$PROJECT_ROOT/dist/Local PDF.app"
APPLICATIONS_DIR="$HOME/Applications"
INSTALLED_APP="$APPLICATIONS_DIR/Local PDF.app"
STAGED_APP="$APPLICATIONS_DIR/.Local PDF-Install.app"
EXPECTED_BUNDLE_ID="com.alexander.localpdf"
APP_PROCESS_NAME="LocalPDF"
WORKFLOW_NAME="Compress PDF Locally.workflow"
SERVICES_DIR="$HOME/Library/Services"
HELPER_DIR="$HOME/Library/Application Support/LocalPDF/bin"

"$PROJECT_ROOT/script/package_app.sh" release
mkdir -p "$APPLICATIONS_DIR" "$SERVICES_DIR" "$HELPER_DIR"

if [ -d "$INSTALLED_APP" ]; then
  actual_bundle_id="$(plutil -extract CFBundleIdentifier raw -o - "$INSTALLED_APP/Contents/Info.plist" 2>/dev/null || true)"
  if [ "$actual_bundle_id" != "$EXPECTED_BUNDLE_ID" ]; then
    echo "Refusing to replace an unrelated app at $INSTALLED_APP" >&2
    exit 73
  fi
fi

rm -rf "$STAGED_APP"
ditto "$SOURCE_APP" "$STAGED_APP"
rm -rf "$INSTALLED_APP"
mv "$STAGED_APP" "$INSTALLED_APP"

cp "$INSTALLED_APP/Contents/Helpers/local-pdf" "$HELPER_DIR/local-pdf"
chmod 755 "$HELPER_DIR/local-pdf"

workflow_destination="$SERVICES_DIR/$WORKFLOW_NAME"
if [ -d "$workflow_destination" ]; then
  workflow_bundle_id="$(plutil -extract CFBundleIdentifier raw -o - "$workflow_destination/Contents/Info.plist" 2>/dev/null || true)"
  workflow_menu_title="$(plutil -extract NSServices.0.NSMenuItem.default raw -o - "$workflow_destination/Contents/Info.plist" 2>/dev/null || true)"
  workflow_document="$workflow_destination/Contents/document.wflow"
  if [ -n "$workflow_bundle_id" ] && [ "$workflow_bundle_id" != "com.alexander.localpdf.quickaction.compress" ]; then
    echo "Refusing to replace an unrelated Quick Action at $workflow_destination" >&2
    exit 73
  fi
  if [ -z "$workflow_bundle_id" ] && { [ "$workflow_menu_title" != "Compress PDF Locally" ] || ! grep -q 'LocalPDF/bin/local-pdf' "$workflow_document" 2>/dev/null; }; then
    echo "Refusing to replace an unrelated Quick Action at $workflow_destination" >&2
    exit 73
  fi
  rm -rf "$workflow_destination"
fi
ditto "$INSTALLED_APP/Contents/Resources/$WORKFLOW_NAME" "$workflow_destination"

pkill -x "$APP_PROCESS_NAME" >/dev/null 2>&1 || true
/usr/bin/open -n "$INSTALLED_APP"
printf 'Installed %s\nCLI: %s\nFinder action: %s\n' \
  "$INSTALLED_APP" "$HELPER_DIR/local-pdf" "$workflow_destination"
