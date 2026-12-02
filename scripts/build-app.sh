#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="Storage Cleaner"
BUNDLE="build/${APP_NAME}.app"
RESOURCES="Sources/StorageCleaner/Resources"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
INSTALL=false
ARCH_FLAGS=""

for argument in "$@"; do
    case "${argument}" in
        --install) INSTALL=true ;;
        --universal) ARCH_FLAGS="--arch arm64 --arch x86_64" ;;
        *)
            echo "Usage: $0 [--install] [--universal]" >&2
            exit 64
            ;;
    esac
done

echo "› Building release binary…"
swift build -c release --product StorageCleaner ${ARCH_FLAGS}
BINARY="$(swift build -c release --product StorageCleaner ${ARCH_FLAGS} --show-bin-path)/StorageCleaner"

if [[ ! -f "${RESOURCES}/AppIcon.icns" ]]; then
    echo "› Rendering app icon…"
    swift scripts/make-icon.swift
fi

echo "› Assembling ${BUNDLE}…"
rm -rf "${BUNDLE}"
mkdir -p "${BUNDLE}/Contents/MacOS" "${BUNDLE}/Contents/Resources"
cp "${BINARY}" "${BUNDLE}/Contents/MacOS/StorageCleaner"
cp "${RESOURCES}/Info.plist" "${BUNDLE}/Contents/Info.plist"
cp "${RESOURCES}/AppIcon.icns" "${BUNDLE}/Contents/Resources/AppIcon.icns"

if [[ "${SIGN_IDENTITY}" == "-" ]]; then
    codesign --force --sign - --timestamp=none "${BUNDLE}"
else
    echo "› Signing with ${SIGN_IDENTITY}…"
    codesign --force --sign "${SIGN_IDENTITY}" --options runtime --timestamp "${BUNDLE}"
fi

if [[ "${INSTALL}" == true ]]; then
    echo "› Installing to /Applications…"
    rm -rf "/Applications/${APP_NAME}.app"
    cp -R "${BUNDLE}" "/Applications/"
    echo "✓ Installed /Applications/${APP_NAME}.app"
else
    echo "✓ Built ${BUNDLE}"
fi
