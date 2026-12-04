#!/bin/bash
# Builds a Mac launcher app for Tools/ (the counterpart of src/Launchers for apps in programs/): universal,
# ad-hoc signed. Needs the Xcode command line tools.
# Usage: build.sh <output.app> <target app relative to the toolkit root> <identifier>
set -euo pipefail
[[ $# -eq 3 ]] || { sed -n '2,4p' "$0" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
app="$1"; target="$2"; ident="$3"
name="$(basename "$app" .app)"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# Same compiled main executable as the other script-based apps: it runs Contents/Resources/main.sh.
/usr/bin/xcrun clang -O2 -arch arm64 -arch x86_64 -mmacosx-version-min=10.13 \
    -o "$app/Contents/MacOS/$name" "$here/../BitLockerKeyEntry/launcher.c"
sed "s|@TARGET@|$target|" "$here/main.sh" > "$app/Contents/Resources/main.sh"
chmod 755 "$app/Contents/MacOS/$name" "$app/Contents/Resources/main.sh"
cp "$here/../Icon/DCToolKit.icns" "$app/Contents/Resources/AppIcon.icns"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>$name</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIdentifier</key><string>local.dctoolkit.launcher.$ident</string>
	<key>CFBundleName</key><string>$name</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>10.13</string>
	<key>LSUIElement</key><true/>
	<key>NSRemovableVolumesUsageDescription</key><string>Opens a tool stored on the toolkit USB drive.</string>
</dict>
</plist>
PLIST
/usr/bin/find "$app" -name '._*' -delete
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
echo "Built $app"
