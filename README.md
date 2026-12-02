# Storage Cleaner

A fast native macOS app that shows what fills your disk, including the space System
Settings hides under "System Data", and cleans it up safely.

## Features

- **Overview**: disk usage and the biggest space users, with advice for each.
- **Space Explorer**: folders sorted by size; double-click to drill down.
- **Large Files**: big files, each marked *Safe to delete*, *Check first*, *Remove in app* or *Keep*.
- **Smart Cleanup**: caches, developer leftovers, old downloads and data of removed apps.
- **Applications**: each app's size including its data, with full uninstall.

Nothing is deleted without confirmation, items go to the Trash, and system folders are
always protected.

## Requirements

macOS 15 or later. Building needs Xcode 16 or a Swift 6 toolchain.

## Build

```bash
./scripts/build-app.sh --install
```

Builds `build/Storage Cleaner.app` and copies it to `/Applications`.

## DMG installer

```bash
./scripts/make-dmg.sh
```

Creates `build/StorageCleaner-<version>.dmg` for Apple silicon and Intel Macs. The app is
not notarized, so on first launch from a download, allow it in
**System Settings › Privacy & Security › Open Anyway**.

## Full Disk Access

For complete results, add Storage Cleaner in
**System Settings › Privacy & Security › Full Disk Access**. After a rebuild, switch it off
and on again.

## Tests

```bash
swift test
```
