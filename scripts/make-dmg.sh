#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="Storage Cleaner"
BUNDLE="build/${APP_NAME}.app"
INFO_PLIST="Sources/StorageCleaner/Resources/Info.plist"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${INFO_PLIST}")"
DMG="build/StorageCleaner-${VERSION}.dmg"
STAGING="build/dmg-staging"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

./scripts/build-app.sh --universal

echo "› Creating ${DMG}…"
rm -rf "${STAGING}" "${DMG}"
mkdir -p "${STAGING}"
cp -R "${BUNDLE}" "${STAGING}/"
ln -s /Applications "${STAGING}/Applications"
if diskutil image create from --help > /dev/null 2>&1; then
    CREATE=(diskutil image create from --format UDZO --volumeName "${APP_NAME}" "${STAGING}" "${DMG}")
else
    CREATE=(hdiutil create -volname "${APP_NAME}" -srcfolder "${STAGING}" -format UDZO -ov "${DMG}")
fi
if ! OUTPUT="$("${CREATE[@]}" 2>&1)"; then
    echo "${OUTPUT}" >&2
    exit 1
fi
rm -rf "${STAGING}"

if [[ "${SIGN_IDENTITY}" != "-" ]]; then
    codesign --force --sign "${SIGN_IDENTITY}" --timestamp "${DMG}"
fi

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    echo "› Notarizing…"
    xcrun notarytool submit "${DMG}" --keychain-profile "${NOTARY_PROFILE}" --wait
    xcrun stapler staple "${DMG}"
fi

echo "✓ Created ${DMG} ($(du -h "${DMG}" | cut -f1 | xargs))"
