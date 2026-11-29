#!/bin/bash
set -eu
source_dir="$(cd "$(dirname "$0")" && pwd)"
build_dir="$source_dir/../../../build/filedraw-keyboard-prototype"
app_dir="$build_dir/FileDraw Keyboard Lab.app"
mkdir -p "$build_dir/modules" "$app_dir/Contents/MacOS"
xcrun swiftc -swift-version 5 -Onone -module-cache-path "$build_dir/modules" \
  "$source_dir/main.swift" "$source_dir/Editor.swift" "$source_dir/Shortcuts.swift" \
  "$source_dir/Drawer.swift" "$source_dir/Theme.swift" "$source_dir/SampleBrowser.swift" \
  "$source_dir/Preview.swift" "$source_dir/Launcher.swift" \
  -o "$build_dir/FileDrawKeyboardLab.new"
cat > "$app_dir/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FileDrawKeyboardLab</string>
<key>CFBundleIdentifier</key><string>local.filemint.prototype.keyboard-lab</string>
<key>CFBundleName</key><string>FileDraw Keyboard Lab</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.4</string>
<key>CFBundleVersion</key><string>5</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
mv -f "$build_dir/FileDrawKeyboardLab.new" "$app_dir/Contents/MacOS/FileDrawKeyboardLab"
codesign --force --sign - "$app_dir"
codesign --verify --strict "$app_dir"
echo "$app_dir"
