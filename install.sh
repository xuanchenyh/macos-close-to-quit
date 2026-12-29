#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root="$(pwd)"
build="$root/build/CloseToQuit.app"
mkdir -p "$build/Contents/MacOS"
xcrun swiftc -O WindowRules.swift -o "$build/Contents/MacOS/CloseToQuit" -framework AppKit
cat > "$build/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>io.github.xuanchenyh.CloseToQuit</string><key>CFBundleName</key><string>关闭即退出</string><key>CFBundleDisplayName</key><string>关闭即退出</string><key>CFBundleExecutable</key><string>CloseToQuit</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.1.0</string><key>LSMinimumSystemVersion</key><string>12.0</string><key>NSHighResolutionCapable</key><true/></dict></plist>
PLIST
codesign --force --sign - "$build"
codesign --verify --strict "$build"
"$build/Contents/MacOS/CloseToQuit" --self-test
if [[ "${1:-}" == "--build-only" ]]; then echo "Built: $build"; exit 0; fi
if [[ "${1:-}" != "" ]]; then echo "Usage: bash install.sh [--build-only]" >&2; exit 2; fi
if [[ ! -d /Applications/Hammerspoon.app && ! -d "$HOME/Applications/Hammerspoon.app" ]]; then
  echo 'Please install Hammerspoon from https://www.hammerspoon.org/ first.' >&2; exit 1
fi
base="$HOME/.hammerspoon"; runtime="$base/close-to-quit"; app="$HOME/Applications/CloseToQuit.app"
mkdir -p "$runtime" "$HOME/Applications"
stamp="$(date +%Y%m%d-%H%M%S)"
if [[ -f "$base/init.lua" ]]; then cp -p "$base/init.lua" "$base/init.lua.before-close-to-quit-$stamp"; else touch "$base/init.lua"; fi
cp "$root/window-rule-store.lua" "$root/auto-quit-last-window.lua" "$runtime/"
if ! grep -Fq '# CLOSE_TO_QUIT_MANAGED' "$base/init.lua"; then
  cat >> "$base/init.lua" <<'LUA'

-- # CLOSE_TO_QUIT_MANAGED BEGIN
dofile(os.getenv('HOME') .. '/.hammerspoon/close-to-quit/window-rule-store.lua')
dofile(os.getenv('HOME') .. '/.hammerspoon/close-to-quit/auto-quit-last-window.lua')
-- # CLOSE_TO_QUIT_MANAGED END
LUA
fi
if [[ -e "$app" ]]; then
  old_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null || true)
  [[ "$old_id" == 'io.github.xuanchenyh.CloseToQuit' ]] || { echo 'Refusing to replace another application.' >&2; exit 1; }
  mkdir -p "$runtime/backups"
  mv "$app" "$runtime/backups/CloseToQuit-$stamp.app"
fi
ditto "$build" "$app"
codesign --verify --strict "$app"
echo 'Installed. Reload Hammerspoon config from its menu. Open ~/Applications/CloseToQuit.app and enable only the apps you want.'
open "$app"
